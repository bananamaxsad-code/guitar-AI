import { handler } from "./index.ts";

function expectEqual(actual: unknown, expected: unknown) {
  if (actual !== expected) {
    throw new Error(`Expected ${expected}, got ${actual}`);
  }
}

const uid = "1bd37ed6-2695-4ebe-baae-66d099f1d603";
const path = "https://example.invalid/guitar-coach";

function request(
  body: unknown = { question: "Как настроить струну?", lang: "ru" },
) {
  return new Request(path, {
    method: "POST",
    headers: {
      Authorization: "Bearer mock-user-token",
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
  });
}

function backend({ member = true, limited = false, openai = true } = {}) {
  const calls: string[] = [];
  const deps = {
    env(name: string) {
      return {
        SUPABASE_URL: "https://project.invalid",
        SUPABASE_SERVICE_ROLE_KEY: "test-server-key",
        OPENAI_API_KEY: openai ? "test-openai-key" : undefined,
      }[name];
    },
    fetch: async (target: URL | Request | string, init?: RequestInit) => {
      const url = new URL(target instanceof Request ? target.url : target);
      calls.push(url.pathname);
      if (url.pathname === "/auth/v1/user") {
        expectEqual(
          new Headers(init?.headers).get("authorization"),
          "Bearer mock-user-token",
        );
        return Response.json({
          id: uid,
          aud: "authenticated",
          role: "authenticated",
          is_anonymous: !member,
          email_confirmed_at: member ? "2026-03-01T10:00:00Z" : null,
        });
      }
      if (url.pathname === "/rest/v1/rpc/consume_coach_request") {
        expectEqual(JSON.parse(String(init?.body)).uid, uid);
        return Response.json(!limited);
      }
      if (url.pathname === "/v1/responses") {
        expectEqual(url.origin, "https://api.openai.com");
        const data = JSON.parse(String(init?.body));
        expectEqual(data.store, false);
        expectEqual(JSON.parse(data.input).question, "Как настроить струну?");
        expectEqual(JSON.parse(data.input).lang, "ru");
        return Response.json({
          status: "completed",
          output: [
            { type: "reasoning", summary: [] },
            {
              type: "message",
              role: "assistant",
              content: [{
                type: "output_text",
                text: "Сыграйте одну открытую струну.",
              }],
            },
          ],
        });
      }
      if (url.pathname === "/auth/v1/admin/users/" + uid) {
        return Response.json({});
      }
      throw new Error("Unexpected request");
    },
  };
  return { deps, calls };
}

Deno.test("GET and POST without authentication are rejected", async () => {
  expectEqual((await handler(new Request(path))).status, 405);
  expectEqual(
    (await handler(new Request(path, { method: "POST" }))).status,
    401,
  );
});

Deno.test("an email-verified member gets an answer through Responses", async () => {
  const { deps, calls } = backend();
  const response = await handler(request(), deps);
  expectEqual(response.status, 200);
  expectEqual((await response.json()).answer, "Сыграйте одну открытую струну.");
  expectEqual(
    calls.join(","),
    "/auth/v1/user,/rest/v1/rpc/consume_coach_request,/v1/responses",
  );
});

Deno.test("guests, excess usage and missing secrets never reach OpenAI", async () => {
  const tests = [
    { member: false, status: 403 },
    { limited: true, status: 429 },
    { openai: false, status: 503 },
  ];
  for (const test of tests) {
    const { deps, calls } = backend(test);
    expectEqual((await handler(request(), deps)).status, test.status);
    expectEqual(calls.includes("/v1/responses"), false);
  }
});

Deno.test("oversized or inconsistent user data is rejected before the model", async () => {
  const { deps, calls } = backend();
  expectEqual(
    (await handler(request({ lang: "ru", question: "О".repeat(4000) }), deps))
      .status,
    400,
  );
  expectEqual(
    (await handler(
      request({
        lang: "en",
        question: "A?",
        stats: {
          lesson: "a1",
          hits: 8,
          attempts: 7,
        },
      }),
      deps,
    )).status,
    400,
  );
  expectEqual(calls.join(","), "/auth/v1/user,/auth/v1/user");
});

Deno.test("account deletion confirms intent and targets only the authenticated user", async () => {
  const { deps, calls } = backend();
  const erase = new Request(path + "/erase", {
    method: "POST",
    headers: {
      Authorization: "Bearer mock-user-token",
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ user_id: "ignored" }),
  });
  const unconfirmed = erase.clone();
  expectEqual((await handler(unconfirmed, deps)).status, 403);
  erase.headers.set("x-guitar-confirm", "delete-self");
  const response = await handler(erase, deps);
  expectEqual(response.status, 200);
  expectEqual((await response.json()).deleted, true);
  expectEqual(calls.at(-1), "/auth/v1/admin/users/" + uid);
});
