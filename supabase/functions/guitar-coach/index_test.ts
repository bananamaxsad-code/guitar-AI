import { handler } from "./index.ts";
Deno.test("no anonymous bypass or GET", async () => {
  for (const [method, code] of [["GET", 405], ["POST", 401]] as const) {
    const result = await handler(
      new Request("https://example.invalid/guitar-coach", { method }),
    );
    if (result.status !== code) throw new Error("Missing auth guard");
  }
});
