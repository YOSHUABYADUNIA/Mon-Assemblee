import { Capacitor } from '@capacitor/core';
import { StatusBar, Style } from '@capacitor/status-bar';
import { SplashScreen } from '@capacitor/splash-screen';

if (Capacitor.isNativePlatform()) {
  window.__MON_ASSEMBLEE_NATIVE__ = true;

  const configureNativeShell = async () => {
    // Dark system-bar style means light/white status icons on the navy launch surface.
    try { await StatusBar.setStyle({ style: Style.Dark }); } catch (_) {}
    try { await SplashScreen.hide(); } catch (_) {}
  };

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', configureNativeShell, { once: true });
  } else {
    configureNativeShell();
  }
}
