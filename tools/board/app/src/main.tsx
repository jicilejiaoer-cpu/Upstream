import { StrictMode, useEffect, useLayoutEffect } from 'react';
import { createRoot } from 'react-dom/client';
import App from './App';
import LoginScreen from './components/LoginScreen';
import MiniBoard from './MiniBoard';
import { logout, pushToast, startSync, useBoard } from './lib/board-store';
import { windowKind } from './lib/desktop';
import './styles.css';

function Root() {
  const authenticated = useBoard((s) => s.authenticated);

  useEffect(startSync, []);

  useLayoutEffect(() => {
    if (windowKind === 'main') {
      void window.qsDesktop?.setWindowMode?.(authenticated ? 'workspace' : 'login');
    }
  }, [authenticated]);

  useEffect(() => {
    if (windowKind !== 'main') return;
    return window.qsDesktop?.onTrayLogout?.(() => {
      logout();
      pushToast('已退出登录', 'info');
    });
  }, []);

  if (windowKind === 'mini') {
    return authenticated ? <MiniBoard /> : null;
  }

  return authenticated ? <App /> : <LoginScreen />;
}

document.body.dataset.window = windowKind;
createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <Root />
  </StrictMode>,
);
