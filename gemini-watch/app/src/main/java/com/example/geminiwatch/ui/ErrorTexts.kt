package com.example.geminiwatch.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import com.example.geminiwatch.R
import com.example.geminiwatch.data.ErrorKind

@Composable
fun errorText(kind: ErrorKind, detail: String?): String = when (kind) {
    ErrorKind.NETWORK -> stringResource(R.string.err_network)
    ErrorKind.AUTH -> stringResource(R.string.err_auth)
    ErrorKind.RATE_LIMIT -> stringResource(R.string.err_rate)
    ErrorKind.EMPTY -> stringResource(R.string.err_empty)
    ErrorKind.SAFETY -> stringResource(R.string.err_safety)
    ErrorKind.TOO_LARGE -> stringResource(R.string.err_too_large)
    ErrorKind.IMAGE_UNSUPPORTED -> stringResource(R.string.err_image)
    ErrorKind.MODEL_NOT_FOUND -> stringResource(R.string.err_model)
    ErrorKind.OTHER -> stringResource(R.string.err_other, detail ?: "?")
}
