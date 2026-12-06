package com.example.geminiwatch.data

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import com.example.geminiwatch.Config
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map

private val Context.dataStore by preferencesDataStore("settings")

data class Settings(
    val model: String = Config.DEFAULT_MODEL,
    val brief: Boolean = false,
    val physics: Boolean = false,
    val blockSwipe: Boolean = false
)

class SettingsStore(private val context: Context) {
    private companion object {
        val MODEL = stringPreferencesKey("model")
        val BRIEF = booleanPreferencesKey("brief")
        val PHYSICS = booleanPreferencesKey("physics")
        val BLOCK = booleanPreferencesKey("block_swipe")
        val KEY = stringPreferencesKey("api_key_enc")
    }

    val settings: Flow<Settings> = context.dataStore.data.map { p ->
        Settings(p[MODEL] ?: Config.DEFAULT_MODEL, p[BRIEF] ?: false, p[PHYSICS] ?: false, p[BLOCK] ?: false)
    }

    val apiKey: Flow<String?> = context.dataStore.data
        .map { p -> p[KEY]?.let { KeyCipher.decrypt(it) } }
        .flowOn(Dispatchers.Default)

    suspend fun saveKey(key: String) {
        val enc = KeyCipher.encrypt(key)
        context.dataStore.edit { it[KEY] = enc }
    }
    suspend fun setModel(v: String) { context.dataStore.edit { it[MODEL] = v } }
    suspend fun setBrief(v: Boolean) { context.dataStore.edit { it[BRIEF] = v } }
    suspend fun setPhysics(v: Boolean) { context.dataStore.edit { it[PHYSICS] = v } }
    suspend fun setBlockSwipe(v: Boolean) { context.dataStore.edit { it[BLOCK] = v } }
}
