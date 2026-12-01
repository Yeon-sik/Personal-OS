package com.yeonsik.note

import android.content.Context
import androidx.annotation.Keep

@Keep
object CredentialContext {
    init { System.loadLibrary("yeonsik_note_lib") }
    external fun initialize(context: Context)
}
