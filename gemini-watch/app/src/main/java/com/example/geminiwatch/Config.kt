package com.example.geminiwatch

object Config {
    const val HISTORY_N = 10          // сколько последних сообщений уходит в запрос
    const val UI_MESSAGES = 50        // сколько сообщений грузим в интерфейс
    const val DEFAULT_MODEL = "gemini-2.5-flash" // проверьте актуальное имя на ai.google.dev
    const val DEFAULT_CAPTION = "Реши задачу по рисунку и объясни по шагам"
    const val MAX_IMAGE_BYTES = 300_000
}
