package com.ateolimite.jogo;

import android.app.Activity;
import android.app.UiModeManager;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.view.inputmethod.InputMethodManager;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

/** A janela do jogo: o navegador interno do Android em tela cheia, lendo os arquivos de dentro do aplicativo. */
public class Jogo extends Activity {
    /** Endereço de mentira: todo pedido é respondido por {@link #arquivo}, menos o login e a conferência dele, que vão ao site do jogo. */
    private static final String CASA = "https://ateolimite.invalid/";
    private static final Map<String, String> TIPOS = new HashMap<>();
    static {
        TIPOS.put("html", "text/html"); TIPOS.put("js", "text/javascript"); TIPOS.put("css", "text/css"); TIPOS.put("json", "application/json");
        TIPOS.put("wasm", "application/wasm"); TIPOS.put("webp", "image/webp"); TIPOS.put("png", "image/png"); TIPOS.put("woff2", "font/woff2");
        TIPOS.put("mp3", "audio/mpeg"); TIPOS.put("ogg", "audio/ogg"); TIPOS.put("m4a", "audio/mp4"); TIPOS.put("opus", "audio/ogg"); TIPOS.put("webm", "audio/webm");
    }
    private WebView web;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= 28) {
            WindowManager.LayoutParams p = getWindow().getAttributes();
            p.layoutInDisplayCutoutMode = Build.VERSION.SDK_INT >= 30 ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS : WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
            getWindow().setAttributes(p);
        }
        if ((getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
        abre();
    }

    private boolean ehTv() {
        UiModeManager m = (UiModeManager) getSystemService(UI_MODE_SERVICE);
        PackageManager p = getPackageManager();
        return m.getCurrentModeType() == Configuration.UI_MODE_TYPE_TELEVISION || p.hasSystemFeature(PackageManager.FEATURE_LEANBACK) || p.hasSystemFeature("amazon.hardware.fire_tv");
    }

    private void abre() {
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(18, 19, 23));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.setOnLongClickListener(v -> true);
        web.setHapticFeedbackEnabled(false);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        s.setUserAgentString(s.getUserAgentString() + " AteOLimite/" + versao() + (ehTv() ? " tv" : " celular"));
        web.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return arquivo(r.getUrl().toString()); }
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !r.getUrl().toString().startsWith(CASA); }
            // Aparelho com pouca memória derruba o navegador interno, não o aplicativo: abre de novo. O progresso já está guardado.
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { fecha(); abre(); return true; }
        });
        setContentView(web, new ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        web.requestFocus();
        web.loadUrl(CASA + "index.html");
    }
    private void fecha() { if (web == null) return; ((ViewGroup) web.getParent()).removeView(web); web.destroy(); web = null; }

    private String versao() {
        try { return getPackageManager().getPackageInfo(getPackageName(), 0).versionName; } catch (PackageManager.NameNotFoundException e) { return "0"; }
    }

    private WebResourceResponse arquivo(String url) {
        if (!BuildConfig.SITE.isEmpty() && (url.equals(BuildConfig.SITE + "/entrar-app") || url.equals(BuildConfig.SITE + "/sessao-app"))) return null;
        if (url.startsWith("data:") || url.startsWith("blob:")) return null;
        Map<String, String> h = Collections.singletonMap("Cache-Control", "no-cache");
        if (url.startsWith(CASA)) {
            String c = url.substring(CASA.length()).split("[?#]")[0];
            String t = TIPOS.get(c.substring(c.lastIndexOf('.') + 1));
            try { return new WebResourceResponse(t == null ? "application/octet-stream" : t, t != null && (t.startsWith("text/") || t.endsWith("json")) ? "utf-8" : null, 200, "OK", h, getAssets().open(c)); } catch (IOException e) { /* não existe: 404 abaixo */ }
        }
        return new WebResourceResponse("text/plain", "utf-8", 404, "Nao achei", h, new ByteArrayInputStream(new byte[0]));
    }

    /** Voltar pertence ao jogo: fecha a tela aberta ou pausa. Só no menu principal ele sai. */
    @Override public boolean dispatchKeyEvent(KeyEvent e) {
        if (e.getKeyCode() == KeyEvent.KEYCODE_BACK && web != null) {
            // O botão B de um controle também vira Voltar no Android; o jogo já o lê direto.
            if (e.getAction() == KeyEvent.ACTION_UP && !e.isCanceled() && (e.getFlags() & KeyEvent.FLAG_FALLBACK) == 0) web.evaluateJavascript("window.__VOLTA__ ? __VOLTA__() : false", v -> { if (!"true".equals(v)) finish(); });
            return true;
        }
        // OK do controle remoto num campo de escrever: o navegador interno não abre o teclado da TV sozinho.
        if ((e.getKeyCode() == KeyEvent.KEYCODE_DPAD_CENTER || e.getKeyCode() == KeyEvent.KEYCODE_ENTER) && e.getAction() == KeyEvent.ACTION_UP && web != null && ehTv())
            web.evaluateJavascript("!!document.activeElement && document.activeElement.matches('input[type=text], input[type=password]')", v -> { if ("true".equals(v) && web != null) ((InputMethodManager) getSystemService(INPUT_METHOD_SERVICE)).showSoftInput(web, 0); });
        return super.dispatchKeyEvent(e);
    }

    @Override public void onWindowFocusChanged(boolean tem) {
        super.onWindowFocusChanged(tem);
        if (!tem) return;
        View d = getWindow().getDecorView();
        if (Build.VERSION.SDK_INT >= 30) {
            WindowInsetsController c = d.getWindowInsetsController();
            if (c != null) { c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE); c.hide(WindowInsets.Type.systemBars()); }
        } else d.setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
    }
    @Override protected void onPause() { if (web != null) web.onPause(); super.onPause(); }
    @Override protected void onResume() { super.onResume(); if (web != null) web.onResume(); }
    @Override protected void onDestroy() { fecha(); super.onDestroy(); }
}
