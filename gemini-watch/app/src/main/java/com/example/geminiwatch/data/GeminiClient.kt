package com.example.geminiwatch.data

import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.callbackFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.channels.awaitClose
import kotlinx.serialization.json.*
import okhttp3.Call
import okhttp3.Callback
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import java.io.IOException
import java.util.concurrent.TimeUnit

enum class ErrorKind { NETWORK, AUTH, RATE_LIMIT, EMPTY, SAFETY, TOO_LARGE, IMAGE_UNSUPPORTED, MODEL_NOT_FOUND, OTHER }

class GeminiException(val kind: ErrorKind, val detail: String? = null) : Exception(detail ?: kind.name)

class ImagePart(val mime: String, val base64: String)
class Turn(val role: String, val text: String, val image: ImagePart?)

object GeminiClient {
    private const val BASE = "https://generativelanguage.googleapis.com/v1beta/models/"

    // Один клиент на всё приложение.
    private val http = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)   // пауза между кусками потока
        .callTimeout(0, TimeUnit.SECONDS)    // общий лимит выключен
        .build()
    private val json = Json { ignoreUnknownKeys = true }

    private fun body(turns: List<Turn>, system: String?): String = buildJsonObject {
        if (system != null) putJsonObject("systemInstruction") {
            putJsonArray("parts") { addJsonObject { put("text", system) } }
        }
        putJsonArray("contents") {
            for (t in turns) addJsonObject {
                put("role", t.role)
                putJsonArray("parts") {
                    t.image?.let { img ->
                        addJsonObject {
                            putJsonObject("inline_data") {
                                put("mime_type", img.mime)
                                put("data", img.base64)
                            }
                        }
                    }
                    addJsonObject { put("text", t.text) }
                }
            }
        }
    }.toString()

    fun stream(apiKey: String, model: String, turns: List<Turn>, system: String?): Flow<String> =
        callbackFlow {
            val req = Request.Builder()
                .url("$BASE$model:streamGenerateContent?alt=sse")
                .header("x-goog-api-key", apiKey)
                .post(body(turns, system).toRequestBody("application/json".toMediaType()))
                .build()
            val call = http.newCall(req)
            call.enqueue(object : Callback {
                override fun onFailure(call: Call, e: IOException) {
                    close(GeminiException(ErrorKind.NETWORK, e.message))
                }

                override fun onResponse(call: Call, response: Response) {
                    response.use { r ->
                        try {
                            if (!r.isSuccessful) {
                                close(mapHttp(r.code, r.body?.string().orEmpty()))
                            } else {
                                val source = r.body!!.source()
                                var got = false
                                while (!source.exhausted()) {
                                    val line = source.readUtf8Line() ?: break
                                    if (!line.startsWith("data:")) continue
                                    val payload = line.removePrefix("data:").trim()
                                    if (payload.isEmpty()) continue
                                    val text = parseChunk(payload)
                                    if (text != null) { got = true; trySend(text) }
                                }
                                if (got) close() else close(GeminiException(ErrorKind.EMPTY))
                            }
                        } catch (e: GeminiException) {
                            close(e)
                        } catch (e: IOException) {
                            close(GeminiException(ErrorKind.NETWORK, e.message))
                        }
                    }
                }
            })
            awaitClose { call.cancel() }
        }.buffer(Channel.UNLIMITED)

    /** Проверка ключа: короткий запрос, берём первый кусок ответа и отменяем поток. */
    suspend fun validate(apiKey: String, model: String) {
        stream(apiKey, model, listOf(Turn("user", "Ответь одним словом: ок", null)), null).first()
    }

    private fun parseChunk(payload: String): String? {
        val root = try { json.parseToJsonElement(payload).jsonObject } catch (e: Exception) { return null }
        root["error"]?.let {
            throw GeminiException(ErrorKind.OTHER, it.jsonObject["message"]?.jsonPrimitive?.contentOrNull)
        }
        root["promptFeedback"]?.jsonObject?.get("blockReason")?.let {
            throw GeminiException(ErrorKind.SAFETY, it.jsonPrimitive.contentOrNull)
        }
        val cand = root["candidates"]?.jsonArray?.firstOrNull()?.jsonObject ?: return null
        val text = cand["content"]?.jsonObject?.get("parts")?.jsonArray
            ?.mapNotNull { it.jsonObject["text"]?.jsonPrimitive?.contentOrNull }
            ?.joinToString("")
        val finish = cand["finishReason"]?.jsonPrimitive?.contentOrNull
        if (text.isNullOrEmpty() && finish in setOf("SAFETY", "PROHIBITED_CONTENT", "BLOCKLIST", "RECITATION"))
            throw GeminiException(ErrorKind.SAFETY, finish)
        return text?.takeIf { it.isNotEmpty() }
    }

    private fun mapHttp(code: Int, body: String): GeminiException {
        val msg = try {
            json.parseToJsonElement(body).jsonObject["error"]?.jsonObject?.get("message")?.jsonPrimitive?.contentOrNull
        } catch (e: Exception) { null }
        val low = (msg ?: body).lowercase()
        val kind = when {
            code == 401 || code == 403 -> ErrorKind.AUTH
            code == 429 -> ErrorKind.RATE_LIMIT
            code == 413 -> ErrorKind.TOO_LARGE
            code == 404 -> ErrorKind.MODEL_NOT_FOUND
            "api key" in low || "api_key_invalid" in low -> ErrorKind.AUTH   // Google отдаёт 400 на неверный ключ
            code == 400 && "image" in low -> ErrorKind.IMAGE_UNSUPPORTED
            code == 400 && ("too large" in low || "payload" in low || "size" in low) -> ErrorKind.TOO_LARGE
            else -> ErrorKind.OTHER
        }
        return GeminiException(kind, "$code ${msg?.take(120) ?: ""}".trim())
    }
}
