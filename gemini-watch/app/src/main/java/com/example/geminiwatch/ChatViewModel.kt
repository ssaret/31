package com.example.geminiwatch

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.example.geminiwatch.data.*
import com.example.geminiwatch.util.ImageEncoder
import com.example.geminiwatch.util.InkStroke
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.*
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

enum class KeyStatus { LOADING, MISSING, PRESENT }
data class UiError(val kind: ErrorKind, val detail: String?)
sealed interface KeyUi {
    data object Idle : KeyUi
    data object Checking : KeyUi
    data object Ok : KeyUi
    data class Failed(val kind: ErrorKind, val detail: String?) : KeyUi
}

class ChatViewModel(app: Application) : AndroidViewModel(app) {
    private val dao = ChatDatabase.get(app).dao()
    private val store = SettingsStore(app)
    private var job: Job? = null

    val settings: StateFlow<Settings> =
        store.settings.stateIn(viewModelScope, SharingStarted.Eagerly, Settings())
    val keyStatus: StateFlow<KeyStatus> =
        store.apiKey.map { if (it == null) KeyStatus.MISSING else KeyStatus.PRESENT }
            .stateIn(viewModelScope, SharingStarted.Eagerly, KeyStatus.LOADING)
    val messages: StateFlow<List<MessageEntity>> =
        dao.observeLast(Config.UI_MESSAGES).map { it.reversed() }
            .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5000), emptyList())

    private val _streaming = MutableStateFlow<String?>(null)
    val streaming: StateFlow<String?> = _streaming.asStateFlow()
    private val _error = MutableStateFlow<UiError?>(null)
    val error: StateFlow<UiError?> = _error.asStateFlow()
    private val _pending = MutableStateFlow<File?>(null)
    val pendingDrawing: StateFlow<File?> = _pending.asStateFlow()
    private val _reattach = MutableStateFlow<Set<Long>>(emptySet())
    val reattach: StateFlow<Set<Long>> = _reattach.asStateFlow()
    private val _keyUi = MutableStateFlow<KeyUi>(KeyUi.Idle)
    val keyUi: StateFlow<KeyUi> = _keyUi.asStateFlow()

    init {
        // Ключ, вшитый при сборке из секрета GEMINI_KEY: сохраняем, только если своего ключа ещё нет.
        val baked = BuildConfig.DEFAULT_API_KEY
        if (baked.isNotBlank()) viewModelScope.launch {
            if (store.apiKey.first() == null) store.saveKey(baked)
        }
    }

    // ---------- ключ ----------
    fun resetKeyUi() { _keyUi.value = KeyUi.Idle }

    fun submitKey(raw: String) {
        val k = raw.trim()
        if (k.isEmpty()) return
        viewModelScope.launch {
            _keyUi.value = KeyUi.Checking
            try {
                val model = store.settings.first().model
                GeminiClient.validate(k, model)
                store.saveKey(k)
                _keyUi.value = KeyUi.Ok
            } catch (e: GeminiException) {
                _keyUi.value = KeyUi.Failed(e.kind, e.detail)
            }
        }
    }

    // ---------- рисунок ----------
    fun setDrawing(strokes: List<InkStroke>) {
        if (strokes.isEmpty()) return
        viewModelScope.launch {
            val f = ImageEncoder.save(getApplication(), strokes)
            _pending.value?.delete()
            _pending.value = f
        }
    }

    fun removeDrawing() { _pending.value?.delete(); _pending.value = null }

    fun toggleReattach(id: Long) {
        _reattach.value = _reattach.value.let { if (id in it) it - id else it + id }
    }

    // ---------- отправка ----------
    fun send(text: String) {
        if (job?.isActive == true) return
        val img = _pending.value
        val caption = text.ifBlank { if (img != null) Config.DEFAULT_CAPTION else return }
        viewModelScope.launch {
            dao.insert(MessageEntity(role = ROLE_USER, text = caption, imagePath = img?.absolutePath))
            _pending.value = null
            runRequest()
        }
    }

    fun sendDrawingOnly() = send("")

    fun retry() { if (job?.isActive != true) runRequest() }
    fun stop() { job?.cancel() }

    private suspend fun buildTurns(): List<Turn> = withContext(Dispatchers.Default) {
        val rows = dao.last(Config.HISTORY_N).reversed().dropWhile { it.role != ROLE_USER }
        val lastId = rows.lastOrNull()?.id
        val again = _reattach.value
        val out = ArrayList<Turn>()
        for (r in rows) {
            // Картинка уходит только у текущего сообщения или у тех, где включено "Прикрепить снова".
            val img = r.imagePath?.takeIf { r.id == lastId || r.id in again }
                ?.let { File(it) }?.takeIf { it.exists() }
                ?.let { ImagePart(ImageEncoder.mime(it), ImageEncoder.base64(it)) }
            val prev = out.lastOrNull()
            if (prev != null && prev.role == r.role) {
                out[out.lastIndex] = Turn(r.role, prev.text + "\n" + r.text, img ?: prev.image)
            } else out.add(Turn(r.role, r.text, img))
        }
        out
    }

    private fun runRequest() {
        job?.cancel()
        job = viewModelScope.launch {
            _error.value = null
            _streaming.value = ""
            val sb = StringBuilder()
            try {
                val key = store.apiKey.first() ?: throw GeminiException(ErrorKind.AUTH)
                val s = store.settings.first()
                val turns = buildTurns()
                GeminiClient.stream(key, s.model, turns, Prompts.build(s.brief, s.physics)).collect {
                    sb.append(it)
                    _streaming.value = sb.toString()
                }
                if (sb.isEmpty()) throw GeminiException(ErrorKind.EMPTY)
                dao.insert(MessageEntity(role = ROLE_MODEL, text = sb.toString()))
                _reattach.value = emptySet()
            } catch (e: CancellationException) {
                // Нажали "Стоп": сохраняем то, что успело прийти.
                if (sb.isNotEmpty()) withContext(NonCancellable) {
                    dao.insert(MessageEntity(role = ROLE_MODEL, text = sb.toString()))
                }
                throw e
            } catch (e: GeminiException) {
                _error.value = UiError(e.kind, e.detail)
            } finally {
                _streaming.value = null
            }
        }
    }

    // ---------- настройки ----------
    fun setModel(v: String) = viewModelScope.launch { store.setModel(v.trim()) }
    fun setBrief(v: Boolean) = viewModelScope.launch { store.setBrief(v) }
    fun setPhysics(v: Boolean) = viewModelScope.launch { store.setPhysics(v) }
    fun setBlockSwipe(v: Boolean) = viewModelScope.launch { store.setBlockSwipe(v) }

    fun clearHistory() {
        viewModelScope.launch {
            job?.cancelAndJoin()
            dao.clear()
            ImageEncoder.deleteAll(getApplication())
            _pending.value = null
            _reattach.value = emptySet()
            _error.value = null
        }
    }
}
