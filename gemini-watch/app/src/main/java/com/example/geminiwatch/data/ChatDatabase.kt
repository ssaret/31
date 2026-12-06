package com.example.geminiwatch.data

import android.content.Context
import androidx.room.*
import kotlinx.coroutines.flow.Flow

const val ROLE_USER = "user"
const val ROLE_MODEL = "model"

@Entity(tableName = "messages")
data class MessageEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val role: String,
    val text: String,
    val imagePath: String? = null,
    val createdAt: Long = System.currentTimeMillis()
)

@Dao
interface MessageDao {
    @Insert suspend fun insert(m: MessageEntity): Long

    // Сначала новые. Потом разворачиваем в коде.
    @Query("SELECT * FROM messages ORDER BY id DESC LIMIT :n")
    suspend fun last(n: Int): List<MessageEntity>

    @Query("SELECT * FROM messages ORDER BY id DESC LIMIT :n")
    fun observeLast(n: Int): Flow<List<MessageEntity>>

    @Query("DELETE FROM messages") suspend fun clear()
}

@Database(entities = [MessageEntity::class], version = 1, exportSchema = false)
abstract class ChatDatabase : RoomDatabase() {
    abstract fun dao(): MessageDao

    companion object {
        @Volatile private var inst: ChatDatabase? = null
        fun get(c: Context): ChatDatabase = inst ?: synchronized(this) {
            inst ?: Room.databaseBuilder(c.applicationContext, ChatDatabase::class.java, "chat.db")
                .build().also { inst = it }
        }
    }
}
