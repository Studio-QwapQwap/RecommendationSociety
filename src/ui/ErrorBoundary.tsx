import { Component, type ErrorInfo, type ReactNode } from 'react';

interface Props {
  children: ReactNode;
}

interface State {
  hasError: boolean;
  message: string;
}

export class ErrorBoundary extends Component<Props, State> {
  state: State = { hasError: false, message: '' };

  static getDerivedStateFromError(error: Error): State {
    return { hasError: true, message: error.message || '알 수 없는 화면 오류가 발생했습니다.' };
  }

  componentDidCatch(error: Error, info: ErrorInfo): void {
    console.error('[RecommendationSociety] Render Error:', error, info);
  }

  render() {
    if (this.state.hasError) {
      return (
        <div className="title-screen">
          <div className="title-card" style={{ maxWidth: 520 }}>
            <h2 style={{ marginTop: 0 }}>⚠️ 화면 표시 중 오류가 발생했습니다</h2>
            <p style={{ fontSize: 13, color: '#57534e', lineHeight: 1.6 }}>{this.state.message}</p>
            <div style={{ display: 'flex', gap: 10 }}>
              <button
                type="button"
                className="btn-primary"
                onClick={() => window.location.reload()}
              >
                🔄 새로고침
              </button>
              <button
                type="button"
                className="btn-secondary"
                onClick={() => {
                  localStorage.removeItem('recommendation_society_save_v1');
                  localStorage.removeItem('recommendation_society_save_v2');
                  window.location.reload();
                }}
              >
                저장 초기화 후 다시 시작
              </button>
            </div>
          </div>
        </div>
      );
    }
    return this.props.children;
  }
}
