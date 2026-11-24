import { useRef, useState, type FormEvent } from 'react';
import {
  ArrowRight,
  Eye,
  EyeOff,
  KeyRound,
  Layers2,
  Minimize2,
  UserRound,
} from 'lucide-react';
import { errorText, login, pushToast, useBoard } from '../lib/board-store';
import { ToastViewport } from './ui';

const PRESET_ACCOUNTS = ['test1', 'test2', 'test3'];

export default function LoginScreen() {
  const initialError = useBoard((s) => s.error);
  const [username, setUsername] = useState(
    () => localStorage.getItem('qingshan-board-account') || '',
  );
  const [password, setPassword] = useState('');
  const [showPwd, setShowPwd] = useState(false);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const pwdRef = useRef<HTMLInputElement>(null);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    if (busy) return;
    setBusy(true);
    setError('');
    try {
      await login(username, password);
      pushToast('登录成功，已同步最新任务', 'success');
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  }

  const isDesktop = Boolean(window.qsDesktop);

  return (
    <main className={`login-shell ${isDesktop ? 'is-desktop-login' : 'is-web-login'}`}>
      <div className="login-card">
        {isDesktop && window.qsDesktop?.minimizeToTray && (
          <button
            type="button"
            className="icon-button ghost xs login-tray-btn"
            onClick={() => void window.qsDesktop?.minimizeToTray?.()}
            title="最小化到系统托盘"
            aria-label="最小化到系统托盘"
          >
            <Minimize2 size={14} />
          </button>
        )}

        <header className="login-hero">
          <span className="login-emblem">
            <Layers2 size={22} />
          </span>
          <div className="login-hero-text">
            <h1>上游协作台</h1>
            <p>发布任务 · 自由认领 · 依赖关系与进度同步</p>
          </div>
        </header>

        <form onSubmit={handleSubmit} className="login-form">
          <div className="login-field">
            <div className="login-label-row">
              <label htmlFor="login-username">成员账号</label>
              <div className="preset-chips" aria-label="快捷填入测试账号">
                {PRESET_ACCOUNTS.map((acc) => (
                  <button
                    key={acc}
                    type="button"
                    className={`preset-account-chip ${username === acc ? 'is-selected' : ''}`}
                    onClick={() => {
                      setUsername(acc);
                      pwdRef.current?.focus();
                    }}
                  >
                    {acc}
                  </button>
                ))}
              </div>
            </div>
            <div className="input-with-icon">
              <UserRound size={15} />
              <input
                id="login-username"
                name="username"
                autoFocus
                required
                spellCheck={false}
                autoComplete="username"
                placeholder="输入团队成员账号"
                value={username}
                onChange={(e) => setUsername(e.target.value)}
              />
            </div>
          </div>

          <div className="login-field">
            <label htmlFor="login-password">登录密码</label>
            <div className="input-with-icon">
              <KeyRound size={15} />
              <input
                ref={pwdRef}
                id="login-password"
                name="password"
                type={showPwd ? 'text' : 'password'}
                required
                autoComplete="current-password"
                placeholder="输入登录密码"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
              />
              <button
                type="button"
                className="icon-button ghost xs pwd-eye"
                onClick={() => setShowPwd(!showPwd)}
                aria-label={showPwd ? '隐藏密码' : '显示密码'}
                tabIndex={-1}
              >
                {showPwd ? <EyeOff size={14} /> : <Eye size={14} />}
              </button>
            </div>
          </div>

          {(error || initialError) && (
            <p role="alert" className="error">
              {error || initialError}
            </p>
          )}

          <button type="submit" className="primary login-submit-btn" disabled={busy}>
            <span>{busy ? '正在连接工作台…' : '登录并进入工作台'}</span>
            {!busy && <ArrowRight size={15} />}
          </button>
        </form>
      </div>

      <ToastViewport />
    </main>
  );
}
