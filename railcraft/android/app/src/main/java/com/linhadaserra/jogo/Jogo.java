package com.linhadaserra.jogo;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Toast;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

/** A janela do jogo: o navegador interno do Android em tela cheia, lendo os arquivos de dentro do aplicativo. */
public class Jogo extends Activity {
    /** Endereço de mentira: todo pedido é respondido por {@link #arquivo}, sem rede. */
    private static final String CASA = "https://linhadaserra.invalid/";
    private static final int ESCOLHER = 1, GUARDAR = 2;
    private static final Map<String, String> TIPOS = new HashMap<>();
    static {
        TIPOS.put("html", "text/html"); TIPOS.put("js", "text/javascript"); TIPOS.put("css", "text/css"); TIPOS.put("json", "application/json");
        TIPOS.put("webp", "image/webp"); TIPOS.put("png", "image/png"); TIPOS.put("jpg", "image/jpeg"); TIPOS.put("svg", "image/svg+xml");
        TIPOS.put("woff2", "font/woff2"); TIPOS.put("woff", "font/woff"); TIPOS.put("mp3", "audio/mpeg"); TIPOS.put("glb", "model/gltf-binary");
    }
    private WebView web;
    private ValueCallback<Uri[]> escolha;
    private String texto;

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

    private void abre() {
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(26, 18, 12));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setVerticalScrollBarEnabled(false);
        web.setHorizontalScrollBarEnabled(false);
        web.setHapticFeedbackEnabled(false);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setTextZoom(100);
        s.setUserAgentString(s.getUserAgentString() + " LinhaDaSerra/" + versao() + " android");
        web.addJavascriptInterface(this, "LinhaApp");
        web.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) { return arquivo(r.getUrl().toString()); }
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !r.getUrl().toString().startsWith(CASA); }
            // Aparelho com pouca memória derruba o navegador interno, não o aplicativo: abre de novo. A partida já está guardada.
            @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { fecha(); abre(); return true; }
        });
        web.setWebChromeClient(new WebChromeClient() {
            /** "Trazer de arquivo", na lista de jogos salvos. */
            @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> volta, FileChooserParams p) {
                if (escolha != null) escolha.onReceiveValue(null);
                escolha = volta;
                Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*");
                try { startActivityForResult(i, ESCOLHER); } catch (ActivityNotFoundException e) { escolha.onReceiveValue(null); escolha = null; }
                return true;
            }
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
        if (url.startsWith("data:") || url.startsWith("blob:")) return null;
        Map<String, String> h = Collections.singletonMap("Cache-Control", "no-cache");
        if (url.startsWith(CASA)) {
            String c = Uri.decode(url.substring(CASA.length()).split("[?#]")[0]);
            String t = TIPOS.get(c.substring(c.lastIndexOf('.') + 1));
            try { return new WebResourceResponse(t == null ? "application/octet-stream" : t, t != null && (t.startsWith("text/") || t.endsWith("json")) ? "utf-8" : null, 200, "OK", h, getAssets().open(c)); } catch (IOException e) { /* não existe: 404 abaixo */ }
        }
        return new WebResourceResponse("text/plain", "utf-8", 404, "Nao achei", h, new ByteArrayInputStream(new byte[0]));
    }

    /** "Exportar", na lista de jogos salvos: a pessoa escolhe a pasta. Chamado pelo jogo. */
    @JavascriptInterface public void guarda(String nome, String conteudo) {
        runOnUiThread(() -> {
            texto = conteudo;
            Intent i = new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("application/json").putExtra(Intent.EXTRA_TITLE, nome);
            try { startActivityForResult(i, GUARDAR); } catch (ActivityNotFoundException e) { diz("Este aparelho não tem onde guardar o arquivo"); }
        });
    }
    private void diz(String t) { Toast.makeText(this, t, Toast.LENGTH_LONG).show(); }

    @Override protected void onActivityResult(int qual, int deu, Intent d) {
        super.onActivityResult(qual, deu, d);
        Uri u = deu == RESULT_OK && d != null ? d.getData() : null;
        if (qual == ESCOLHER && escolha != null) { escolha.onReceiveValue(u == null ? null : new Uri[] { u }); escolha = null; }
        if (qual == GUARDAR && u != null && texto != null) {
            try (OutputStream o = getContentResolver().openOutputStream(u, "wt")) { o.write(texto.getBytes(StandardCharsets.UTF_8)); diz("Jogo exportado"); } catch (IOException | RuntimeException e) { diz("Não foi possível exportar"); }
        }
        if (qual == GUARDAR) texto = null;
    }

    /** Voltar pertence ao jogo: fecha o que estiver aberto ou pausa. Só no menu principal ele sai. */
    @Override public boolean dispatchKeyEvent(KeyEvent e) {
        if (e.getKeyCode() == KeyEvent.KEYCODE_BACK && web != null) {
            if (e.getAction() == KeyEvent.ACTION_UP && !e.isCanceled()) web.evaluateJavascript("window.__VOLTA__ ? __VOLTA__() : 'maquete'", v -> {
                if (web == null || "true".equals(v)) return;
                // Da maquete volta para o menu do jogo.
                if ("\"maquete\"".equals(v)) web.loadUrl(CASA + "index.html"); else finish();
            });
            return true;
        }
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
    /** Fora da frente o jogo se cala e guarda a partida; o navegador interno só dorme depois disso. */
    private void fora(boolean f) { if (web != null) web.evaluateJavascript("window.__FORA__ && __FORA__(" + f + ")", null); }
    @Override protected void onPause() { fora(true); super.onPause(); }
    @Override protected void onStop() { if (web != null) web.onPause(); super.onStop(); }
    @Override protected void onStart() { super.onStart(); if (web != null) web.onResume(); }
    @Override protected void onResume() { super.onResume(); fora(false); }
    @Override protected void onDestroy() { fecha(); super.onDestroy(); }
}
