package com.billetaudioworks.footagefinder;

import android.app.Activity;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.CookieManager;
import android.widget.FrameLayout;

// Footage Finder for Android: opens Footage Finder running on Fast's tower (over Tailscale). Everything is
// saved on the tower, so the phone and the PC stay in sync. The first time, paste the phone link from the PC.
public class MainActivity extends Activity {
    private WebView web; private FrameLayout root; private View fullView; private WebChromeClient.CustomViewCallback fullCb;
    private SharedPreferences prefs;
    static final String DEFAULT_URL = "http://ryzen9tower.tailf1d39e.ts.net:8765/";

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        requestWindowFeature(Window.FEATURE_NO_TITLE);
        getWindow().setStatusBarColor(Color.rgb(14, 15, 18));
        prefs = getSharedPreferences("ff", MODE_PRIVATE);
        root = new FrameLayout(this); root.setBackgroundColor(Color.rgb(14, 15, 18));
        web = new WebView(this); root.addView(web); setContentView(root);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setMediaPlaybackRequiresUserGesture(false);
        s.setLoadWithOverviewMode(true); s.setUseWideViewPort(true); s.setBuiltInZoomControls(false);
        s.setUserAgentString(s.getUserAgentString() + " FootageFinderAndroid/1.0");
        CookieManager.getInstance().setAcceptCookie(true);
        web.addJavascriptInterface(new Bridge(), "FFAndroid");
        web.setWebViewClient(new WebViewClient() {
            @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                Uri u = r.getUrl();
                if (u.getPort() == 8765 || "file".equals(u.getScheme())) return false;
                startActivity(new Intent(Intent.ACTION_VIEW, u)); return true;
            }
            @Override public void onReceivedError(WebView v, int code, String desc, String url) {
                if (url != null && url.startsWith("http")) v.loadUrl("file:///android_asset/setup.html?err=" + Uri.encode(desc));
            }
        });
        web.setWebChromeClient(new WebChromeClient() {
            @Override public void onShowCustomView(View v, CustomViewCallback cb) {
                fullView = v; fullCb = cb; root.addView(v, new FrameLayout.LayoutParams(-1, -1)); web.setVisibility(View.GONE);
                getWindow().addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN);
            }
            @Override public void onHideCustomView() {
                if (fullView != null) { root.removeView(fullView); fullView = null; }
                web.setVisibility(View.VISIBLE); getWindow().clearFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN);
                if (fullCb != null) fullCb.onCustomViewHidden();
            }
        });
        Uri link = getIntent() != null ? getIntent().getData() : null;
        if (link != null) { save(link.toString()); web.loadUrl(link.toString()); }
        else if (prefs.getString("url", "").isEmpty()) web.loadUrl("file:///android_asset/setup.html");
        else web.loadUrl(prefs.getString("url", DEFAULT_URL));
    }
    @Override protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (i.getData() != null) { save(i.getData().toString()); web.loadUrl(i.getData().toString()); }
    }
    void save(String link) {
        Uri u = Uri.parse(link);
        prefs.edit().putString("url", u.getScheme() + "://" + u.getAuthority() + "/").apply();
    }
    class Bridge {
        @JavascriptInterface public void connect(final String link) {
            runOnUiThread(new Runnable() { public void run() {
                String l = link.trim(); if (!l.startsWith("http")) l = "http://" + l;
                save(l); web.loadUrl(l);
            }});
        }
        @JavascriptInterface public String saved() { return prefs.getString("url", ""); }
        @JavascriptInterface public void retry() { runOnUiThread(new Runnable() { public void run() { web.loadUrl(prefs.getString("url", DEFAULT_URL)); } }); }
    }
    @Override public void onBackPressed() {
        if (fullView != null) { web.getWebChromeClient().onHideCustomView(); return; }
        if (web.canGoBack()) web.goBack(); else super.onBackPressed();
    }
}
