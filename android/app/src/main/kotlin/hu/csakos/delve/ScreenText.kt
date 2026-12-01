package hu.csakos.delve

import android.app.assist.AssistStructure
import android.graphics.Matrix
import android.graphics.RectF
import android.os.Build
import android.text.InputType
import android.view.View

/**
 * The text of the screen from the AssistStructure the system hands the
 * assistant (V1b – the V0 probe's Screen.kt, checked on the Pixel): visible
 * text, content descriptions and hints, in tree order. Only what is inside
 * the window counts: a node's place is its parents' offsets, scrolls and
 * transformations (the launcher keeps every home page in the tree, side by
 * side, scrolled). Password fields, nodes the app blocked from the assistant
 * and fully transparent ones are left out.
 *
 * The web domains of the nodes on the screen tell whether a browser's
 * webUri is the page shown (V0: Firefox reported the last page while a new
 * tab was up).
 */
object ScreenText {
    /** At most this much text goes to the agent. */
    const val CAP = 6000

    class Scan(
        val text: String,
        val truncated: Boolean,
        val domains: Set<String>,
    )

    fun scan(structure: AssistStructure): Scan {
        val domains = LinkedHashSet<String>()
        val lines = mutableListOf<String>()

        fun clean(raw: CharSequence?): String? =
            raw?.toString()?.replace(Regex("\\s+"), " ")?.trim()?.takeIf { it.isNotEmpty() }

        /** The node's own text, else its description, else its hint. */
        fun textOf(node: AssistStructure.ViewNode): String? =
            clean(node.text) ?: clean(node.contentDescription) ?: clean(node.hint)

        fun walk(node: AssistStructure.ViewNode, parent: Matrix, area: RectF, parentOnScreen: Boolean) {
            if (node.visibility != View.VISIBLE || node.alpha == 0f) return
            if (node.isAssistBlocked) return
            // parent's content space → this node's own space
            val m = Matrix(parent)
            m.preTranslate(node.left.toFloat(), node.top.toFloat())
            node.transformation?.let { m.preConcat(it) }
            val onScreen = if (node.width <= 0 || node.height <= 0) {
                // no size given (some virtual nodes): where its parent is
                parentOnScreen
            } else {
                val r = RectF(0f, 0f, node.width.toFloat(), node.height.toFloat())
                m.mapRect(r)
                RectF.intersects(r, area)
            }
            if (onScreen && Build.VERSION.SDK_INT >= 26) {
                node.webDomain?.let { domains.add(it.lowercase()) }
            }
            if (onScreen && !isPassword(node)) {
                val text = textOf(node)
                if (text != null && lines.lastOrNull() != text) lines.add(text)
            }
            // the children are placed in the scrolled content
            m.preTranslate(-node.scrollX.toFloat(), -node.scrollY.toFloat())
            for (i in 0 until node.childCount) walk(node.getChildAt(i), m, area, onScreen)
        }

        for (i in 0 until structure.windowNodeCount) {
            val window = structure.getWindowNodeAt(i)
            val area = RectF(0f, 0f, window.width.toFloat(), window.height.toFloat())
            walk(window.rootViewNode, Matrix(), area, true)
        }
        val text = lines.joinToString("\n")
        return Scan(
            text = text.take(CAP),
            truncated = text.length > CAP,
            domains = domains,
        )
    }

    /** [host] (the browser's webUri) is the site of one of [domains]. */
    fun sameSite(domains: Set<String>, host: String): Boolean {
        val h = host.lowercase().removePrefix("www.")
        return domains.any {
            val d = it.removePrefix("www.")
            d == h || d.endsWith(".$h") || h.endsWith(".$d")
        }
    }

    private fun isPassword(node: AssistStructure.ViewNode): Boolean {
        if (Build.VERSION.SDK_INT < 26) return false
        val type = node.inputType
        val cls = type and InputType.TYPE_MASK_CLASS
        val variation = type and InputType.TYPE_MASK_VARIATION
        if (cls == InputType.TYPE_CLASS_TEXT && (
                variation == InputType.TYPE_TEXT_VARIATION_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD ||
                    variation == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD
                )
        ) {
            return true
        }
        if (cls == InputType.TYPE_CLASS_NUMBER && variation == InputType.TYPE_NUMBER_VARIATION_PASSWORD) {
            return true
        }
        return node.autofillHints?.any { it.contains("password", ignoreCase = true) } == true
    }
}
