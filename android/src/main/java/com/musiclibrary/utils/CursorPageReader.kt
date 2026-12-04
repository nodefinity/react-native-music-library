package com.musiclibrary.utils

internal data class CursorPage<T>(
  val items: List<T>,
  val hasNextPage: Boolean,
)

internal fun <T> readCursorPage(
  canReadFirst: Boolean,
  maxItems: Int,
  readItem: () -> T?,
  moveToNext: () -> Boolean,
  isAfterLast: () -> Boolean,
): CursorPage<T> {
  val items = mutableListOf<T>()
  var canReadCurrent = canReadFirst

  while (canReadCurrent && items.size < maxItems) {
    try {
      readItem()?.let(items::add)
    } catch (_: Exception) {
      // Skip rows that cannot be converted, but always advance below.
    }

    canReadCurrent = moveToNext()
  }

  var hasNextPage = false
  while (canReadCurrent && !isAfterLast()) {
    val hasValidRow = try {
      readItem() != null
    } catch (_: Exception) {
      false
    }
    if (hasValidRow) {
      hasNextPage = true
      break
    }
    canReadCurrent = moveToNext()
  }

  return CursorPage(
    items = items,
    hasNextPage = hasNextPage,
  )
}
