import { Capacitor } from '@capacitor/core';
import { StatusBar, Style } from '@capacitor/status-bar';
import { SplashScreen } from '@capacitor/splash-screen';

if (Capacitor.isNativePlatform()) {
  window.__MON_ASSEMBLEE_NATIVE__ = true;
  const configureNativeShell = async () => {
    try { await StatusBar.setOverlaysWebView({ overlay: false }); } catch (_) {}
    try { await StatusBar.setBackgroundColor({ color: '#14263D' }); } catch (_) {}
    try { await StatusBar.setStyle({ style: Style.Light }); } catch (_) {}
    try { await SplashScreen.hide(); } catch (_) {}
  };
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', configureNativeShell, { once: true });
  } else {
    configureNativeShell();
  }
}
