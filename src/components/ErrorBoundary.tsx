import { Component, type ErrorInfo, type ReactNode } from 'react';
import { captureException } from '../observability/sentry';

interface ErrorBoundaryProps {
  children: ReactNode;
}

interface ErrorBoundaryState {
  error: Error | null;
}

export default class ErrorBoundary extends Component<ErrorBoundaryProps, ErrorBoundaryState> {
  state: ErrorBoundaryState = { error: null };

  static getDerivedStateFromError(error: Error): ErrorBoundaryState {
    return { error };
  }

  componentDidCatch(error: Error, errorInfo: ErrorInfo) {
    console.error('Dashboard render failed:', error, errorInfo);
    void captureException(error);
  }

  render() {
    if (!this.state.error) {
      return this.props.children;
    }

    return (
      <div className="min-h-screen bg-gray-900 text-white p-8">
        <div className="max-w-3xl mx-auto bg-gray-800 border border-red-500/40 rounded-lg p-6">
          <h1 className="text-2xl font-bold mb-2">Dashboard failed to load</h1>
          <p className="text-gray-300 mb-4">
            The app is running, but a browser-side error prevented the dashboard from rendering.
          </p>
          <pre className="bg-gray-950 border border-gray-700 rounded p-4 overflow-auto text-sm text-red-200">
            {this.state.error.message}
          </pre>
        </div>
      </div>
    );
  }
}
