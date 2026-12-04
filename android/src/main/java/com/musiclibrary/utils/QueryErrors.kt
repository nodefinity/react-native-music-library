package com.musiclibrary.utils

import com.facebook.react.bridge.Promise

internal interface CodedQueryException {
  val code: String
}

internal class TrackNotFoundException(trackId: String) :
  NoSuchElementException("Track with id $trackId not found"), CodedQueryException {
  override val code = "TRACK_NOT_FOUND"
}

internal fun Promise.rejectQueryError(error: Throwable, fallbackMessage: String) {
  if (error is SecurityException) {
    reject("PERMISSION_DENIED", error.message, error)
    return
  }

  if (error is CodedQueryException) {
    reject(error.code, error.message, error)
    return
  }

  reject("QUERY_ERROR", "$fallbackMessage: ${error.message}", error)
}
