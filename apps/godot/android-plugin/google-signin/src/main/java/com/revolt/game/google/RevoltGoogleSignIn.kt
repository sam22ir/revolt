package com.revolt.game.google

import androidx.credentials.CredentialManager
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.GetCredentialRequest
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Godot singleton "RevoltGoogleSignIn": opens Android's Credential Manager account chooser and returns a Google ID token
 * for the web client ID. The server verifies the token; nothing is decided here.
 * GDScript side: scripts/platform/google_sign_in.gd.
 */
class RevoltGoogleSignIn(godot: Godot) : GodotPlugin(godot) {
    override fun getPluginName() = "RevoltGoogleSignIn"

    override fun getPluginSignals() = setOf(
        SignalInfo("signInSuccess", String::class.java),
        SignalInfo("signInFailure", String::class.java),
    )

    @UsedByGodot
    fun signIn(serverClientId: String) {
        val activity = activity ?: return emitSignal("signInFailure", "no_activity|")
        // The explicit "Sign in with Google" flow: always shows the account chooser, even for a first sign-in.
        val option = GetSignInWithGoogleOption.Builder(serverClientId).build()
        val request = GetCredentialRequest.Builder().addCredentialOption(option).build()
        CoroutineScope(Dispatchers.Main).launch {
            try {
                val result = CredentialManager.create(activity).getCredential(activity, request)
                val token = GoogleIdTokenCredential.createFrom(result.credential.data).idToken
                emitSignal("signInSuccess", token)
            } catch (e: GetCredentialCancellationException) {
                emitSignal("signInFailure", "cancelled")
            } catch (e: GetCredentialException) {
                // "<type>|<message>": the type names the cause (no credential, interrupted, ...), the message is Google's text.
                emitSignal("signInFailure", "${e.type.substringAfterLast('.')}|${e.message ?: ""}")
            } catch (e: Throwable) {
                emitSignal("signInFailure", "${e.javaClass.simpleName}|${e.message ?: ""}")
            }
        }
    }

    /** Forgets Credential Manager's signed-in state after a sign-out in the game. */
    @UsedByGodot
    fun signOut() {
        val activity = activity ?: return
        CoroutineScope(Dispatchers.Main).launch {
            try {
                CredentialManager.create(activity).clearCredentialState(ClearCredentialStateRequest())
            } catch (e: Throwable) {
                // Nothing to report: the game already signed the player out.
            }
        }
    }
}
