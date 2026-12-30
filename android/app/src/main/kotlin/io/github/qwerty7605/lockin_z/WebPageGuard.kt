package io.github.qwerty7605.lockin_z

import android.graphics.Bitmap
import android.net.http.SslError
import android.os.Build
import android.os.Message
import android.os.SystemClock
import android.view.View
import android.webkit.ConsoleMessage
import android.webkit.JsPromptResult
import android.webkit.JsResult
import android.webkit.RenderProcessGoneDetail
import android.webkit.SslErrorHandler
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.annotation.RequiresApi
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebChromeClientProxyApi.SecureWebChromeClient
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import io.flutter.plugins.webviewflutter.WebViewProxyApi.WebViewPlatformView

/**
 * Stands between web pages and the app, for web_page.dart.
 *
 * webview_flutter passes on everything that happens on a page, so one that
 * logs lines or loads pictures without end would keep the app too busy to
 * answer. And Android closes an app whose web page crashes, unless the app
 * says it can do without. With this, only what the app uses reaches it, and
 * a page that crashes, takes all memory or never lets go ends by itself.
 */
class WebPageGuard : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var binding: FlutterPlugin.FlutterPluginBinding? = null
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        this.binding = binding
        channel = MethodChannel(binding.binaryMessenger, "lockin_z/web_page").also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        this.binding = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val identifier = (call.arguments as? Number)?.toLong()
        val page = binding?.let { binding ->
            identifier?.let { WebViewFlutterAndroidExternalApi.getWebView(binding, it) }
        }
        if (page !is WebViewPlatformView) return result.error("no_page", "No such page", null)
        when (call.method) {
            "guard" -> guard(page, ended = result)
            "end" -> {
                end(page)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /**
     * Guards [page] from now on. Answers [ended] only once its process has,
     * after which it can't show anything again.
     */
    private fun guard(page: WebViewPlatformView, ended: MethodChannel.Result) {
        // Only a touch opens windows; see PageRequests.
        page.settings.javaScriptCanOpenWindowsAutomatically = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // A device short of memory takes back the page's before the
            // app's, and first of all while web search is closed.
            page.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_BOUND, true)
        }
        val requests = PageRequests(page, page.webChromeClient ?: return)
        // The page tells it who hears of its events, now and once that's
        // the guard. Android 7 doesn't say so if asked.
        page.webChromeClient = requests
        requests.events?.let { page.webViewClient = PageEvents(it, ended) }
    }
}

/** Ends [page]'s process. PageEvents hears of it. */
private fun end(page: WebView) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
        page.webViewRenderProcess?.terminate()
    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        // How Android's WebView was ended before there was a call for it.
        page.loadUrl("chrome://kill")
    }
}

/**
 * Passes on to [app] what it uses of what happens on a page. The rest, like
 * each thing a page loads, isn't, and Android's own answers go for what's
 * asked, such as for a name and password.
 */
private class PageEvents(
    private val app: WebViewClient,
    private val ended: MethodChannel.Result,
) : WebViewClient() {
    private var hasEnded = false

    /** The last thing that wasn't opened, as it couldn't prove it's real. */
    private var refused: Pair<SslErrorHandler, SslError>? = null

    override fun onPageStarted(view: WebView, url: String?, favicon: Bitmap?) {
        refused = null
        app.onPageStarted(view, url, favicon)
    }

    override fun onPageFinished(view: WebView, url: String?) {
        // Android says so of a page that wasn't opened too. Only that tells
        // it from a picture or such on a page.
        val (handler, error) = refused ?: return app.onPageFinished(view, url)
        if (error.url != url) return app.onPageFinished(view, url)
        refused = null
        app.onReceivedSslError(view, handler, error)
    }

    override fun onReceivedSslError(view: WebView, handler: SslErrorHandler, error: SslError) {
        // Someone may be pretending to be that website.
        handler.cancel()
        refused = handler to error
    }

    override fun doUpdateVisitedHistory(view: WebView, url: String?, isReload: Boolean) =
        app.doUpdateVisitedHistory(view, url, isReload)

    override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
        // Frames load what they show.
        request.isForMainFrame && app.shouldOverrideUrlLoading(view, request)

    override fun onReceivedError(
        view: WebView,
        request: WebResourceRequest,
        error: WebResourceError,
    ) {
        if (request.isForMainFrame) app.onReceivedError(view, request, error)
    }

    @RequiresApi(Build.VERSION_CODES.O)
    override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
        if (!hasEnded) {
            hasEnded = true
            ended.success(null)
        }
        // Android closes the app otherwise.
        return true
    }
}

/** Passes on to [app] what it uses of what [page] asks for. */
private class PageRequests(
    private val page: WebView,
    private val app: WebChromeClient,
) : SecureWebChromeClient() {
    /** Who hears of what happens on the page. */
    var events: WebViewClient? = null
        private set

    /** The lines logged since [linesSince]. */
    private var lines = 0
    private var linesSince = 0L

    /** The last window a link opened, until it says where it leads. */
    private var window: WebView? = null

    override fun setWebViewClient(webViewClient: WebViewClient) {
        super.setWebViewClient(webViewClient)
        events = webViewClient
    }

    override fun onProgressChanged(view: WebView, newProgress: Int) =
        app.onProgressChanged(view, newProgress)

    override fun onShowCustomView(view: View?, callback: CustomViewCallback?) =
        app.onShowCustomView(view, callback)

    override fun onHideCustomView() = app.onHideCustomView()

    override fun onJsAlert(
        view: WebView?,
        url: String?,
        message: String?,
        result: JsResult?,
    ): Boolean = app.onJsAlert(view, url, message?.take(LONGEST_MESSAGE), result)

    override fun onJsConfirm(
        view: WebView?,
        url: String?,
        message: String?,
        result: JsResult?,
    ): Boolean = app.onJsConfirm(view, url, message?.take(LONGEST_MESSAGE), result)

    override fun onJsPrompt(
        view: WebView?,
        url: String?,
        message: String?,
        defaultValue: String?,
        result: JsPromptResult,
    ): Boolean {
        result.cancel()
        return true
    }

    /** Pages can't hold on to the user when they leave. */
    override fun onJsBeforeUnload(
        view: WebView?,
        url: String?,
        message: String?,
        result: JsResult,
    ): Boolean {
        result.confirm()
        return true
    }

    /**
     * Nothing reads what pages log. One that does so without end is ended:
     * just taking its lines in keeps the app too busy to answer.
     */
    override fun onConsoleMessage(consoleMessage: ConsoleMessage?): Boolean {
        val now = SystemClock.elapsedRealtime()
        if (now - linesSince > LINES_MILLIS) {
            linesSince = now
            lines = 0
        }
        if (++lines == MOST_LINES) end(page)
        return true
    }

    /**
     * Opens links meant for a window of their own in the page itself, as
     * there's only one. Pages can't open windows by themselves.
     */
    override fun onCreateWindow(
        view: WebView,
        isDialog: Boolean,
        isUserGesture: Boolean,
        resultMsg: Message,
    ): Boolean {
        val transport = resultMsg.obj as? WebView.WebViewTransport
        if (!isUserGesture || transport == null) return false
        window?.destroy()
        // Shows nothing, and runs no scripts: it's only asked where the link
        // leads.
        val opened = WebView(view.context)
        opened.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                window: WebView,
                request: WebResourceRequest,
            ): Boolean {
                val refused = events?.shouldOverrideUrlLoading(view, request) ?: true
                if (!refused) view.loadUrl(request.url.toString())
                window.post { close(window) }
                return true
            }

            @RequiresApi(Build.VERSION_CODES.O)
            override fun onRenderProcessGone(
                window: WebView,
                detail: RenderProcessGoneDetail,
            ): Boolean {
                close(window)
                return true
            }
        }
        window = opened
        transport.webView = opened
        resultMsg.sendToTarget()
        return true
    }

    private fun close(opened: WebView) {
        if (window !== opened) return
        window = null
        opened.destroy()
    }

    private companion object {
        /** The most of a page's message that's passed on, in characters. */
        const val LONGEST_MESSAGE = 10_000

        /** The most lines a page may log in this long. */
        const val MOST_LINES = 3_000
        const val LINES_MILLIS = 5_000L
    }
}
