package com.example.geminiwatch.util

object MarkdownCleaner {
    private val headers = Regex("(?m)^\\s{0,3}#{1,6}\\s*")
    private val bullets = Regex("(?m)^(\\s*)[*+-]\\s+")
    private val inlineMath = Regex("""\$([^$\n]+)\$""")
    private val frac = Regex("""\\frac\{([^{}]*)\}\{([^{}]*)\}""")

    fun clean(src: String): String {
        var s = src.replace("\r", "")
        s = s.replace(headers, "")
        s = s.replace("**", "").replace("__", "").replace("`", "")
        s = s.replace(bullets, "$1• ")
        s = s.replace(inlineMath, "$1")
        s = s.replace(frac, "($1)/($2)")
        s = s.replace("\\cdot", "·").replace("\\times", "×").replace("\\circ", "°")
            .replace("\\(", "").replace("\\)", "").replace("\\[", "").replace("\\]", "")
            .replace("\\,", " ").replace("\\sin", "sin").replace("\\cos", "cos").replace("\\tan", "tan")
        return s.trim()
    }
}
