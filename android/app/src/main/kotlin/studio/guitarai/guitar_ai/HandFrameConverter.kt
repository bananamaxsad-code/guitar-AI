package studio.guitarai.guitar_ai

import com.google.mediapipe.framework.image.ByteBufferImageBuilder
import com.google.mediapipe.framework.image.MPImage
import java.nio.ByteBuffer
import kotlin.math.max
import kotlin.math.min

/** Resample into upright preview coordinates without allocating bitmaps. */
internal class HandFrameConverter {
    private data class Format(
        val width: Int, val height: Int, val rotation: Int, val mirror: Boolean,
        val yRow: Int, val uRow: Int, val uStep: Int, val vRow: Int, val vStep: Int,
    )

    private class Layout(input: Format) {
        private val sideways = input.rotation == 90 || input.rotation == 270
        private val uprightWidth = if (sideways) input.height else input.width
        private val uprightHeight = if (sideways) input.width else input.height
        private val longestEdge = max(uprightWidth, uprightHeight)
        private val scale = min(512, longestEdge)
        val width = max(1, uprightWidth * scale / longestEdge)
        val height = max(1, uprightHeight * scale / longestEdge)
        val rgba: ByteBuffer = ByteBuffer.allocateDirect(width * height * 4)

        private fun sample(index: Int, size: Int, extent: Int): Int =
            (2 * index + 1) * extent / (2 * size)

        private val horizontal = IntArray(width) { i ->
            val x = sample(i, width, uprightWidth)
            val oriented = if (input.mirror) uprightWidth - 1 - x else x
            if (input.rotation == 90 || input.rotation == 180) uprightWidth - 1 - oriented
            else oriented
        }
        private val vertical = IntArray(height) { j ->
            val y = sample(j, height, uprightHeight)
            if (input.rotation == 180 || input.rotation == 270) uprightHeight - 1 - y else y
        }

        // At right angles, each raw axis depends on one oriented axis only.
        val yCol = IntArray(width) { x -> horizontal[x] * if (sideways) input.yRow else 1 }
        val yRow = IntArray(height) { y -> vertical[y] * if (sideways) 1 else input.yRow }
        val uCol = IntArray(width) { x -> horizontal[x] / 2 * if (sideways) input.uRow else input.uStep }
        val uRow = IntArray(height) { y -> vertical[y] / 2 * if (sideways) input.uStep else input.uRow }
        val vCol = IntArray(width) { x -> horizontal[x] / 2 * if (sideways) input.vRow else input.vStep }
        val vRow = IntArray(height) { y -> vertical[y] / 2 * if (sideways) input.vStep else input.vRow }
        val gridCols = IntArray(64) { yCol[sample(it, 64, width)] }
        val gridRows = IntArray(64) { yRow[sample(it, 64, height)] }
    }

    private var format: Format? = null
    private var layout: Layout? = null

    fun clear() {
        format = null
        layout = null
    }

    fun convert(args: Map<*, *>): Pair<MPImage, ByteArray> {
        val uRow = args["chroma"] as Int
        val uStep = args["stride"] as Int
        val next = Format(
            args["width"] as Int, args["height"] as Int,
            (args["rotation"] as Int).mod(360), args["front"] == true,
            args["row"] as Int, uRow, uStep,
            args["vRow"] as? Int ?: uRow, args["vStride"] as? Int ?: uStep,
        )
        require(next.width in 1..8192 && next.height in 1..8192 && next.rotation % 90 == 0)
        if (next != format) {
            layout = Layout(next)
            format = next
        }
        val frame = checkNotNull(layout)
        val y = args["y"] as ByteArray
        val u = args["u"] as ByteArray
        val v = args["v"] as ByteArray
        val rgba = frame.rgba
        rgba.clear()
        for (row in 0 until frame.height) {
            val yi = frame.yRow[row]
            val ui = frame.uRow[row]
            val vi = frame.vRow[row]
            for (col in 0 until frame.width) {
                val luma = luma(y[yi + frame.yCol[col]])
                val cb = (u[ui + frame.uCol[col]].toInt() and 255) - 128
                val cr = (v[vi + frame.vCol[col]].toInt() and 255) - 128
                val r = ((luma + 409 * cr + 128) shr 8).coerceIn(0, 255)
                val g = ((luma - 100 * cb - 208 * cr + 128) shr 8).coerceIn(0, 255)
                val b = ((luma + 516 * cb + 128) shr 8).coerceIn(0, 255)
                rgba.putInt((r shl 24) or (g shl 16) or (b shl 8) or 255)
            }
        }
        rgba.flip()
        val grid = ByteArray(4096) { i ->
            val source = y[frame.gridRows[i / 64] + frame.gridCols[i % 64]]
            (((luma(source) + 128) shr 8).coerceAtMost(255)).toByte()
        }
        val image = ByteBufferImageBuilder(rgba, frame.width, frame.height, MPImage.IMAGE_FORMAT_RGBA)
        return image.build() to grid
    }

    private fun luma(value: Byte): Int = ((value.toInt() and 255) - 16).coerceAtLeast(0) * 298
}
