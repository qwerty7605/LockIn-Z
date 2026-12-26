package io.github.qwerty7605.lockin_z

import android.app.Application

/** The app as Android starts it, for its screen, alarms and widgets alike. */
class LockInZ : Application() {
    override fun onCreate() {
        super.onCreate()
        Crashes.note(this)
    }
}
