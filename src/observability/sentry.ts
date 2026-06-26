// Frontend error tracking behind the VITE_SENTRY_DSN env flag. @sentry/react is
// imported lazily (dynamic import) so it ships as a separate chunk that is only
// fetched when a DSN is configured — zero cost and no network calls otherwise.
let enabled = false;

export async function initSentry(): Promise<void> {
  const dsn = import.meta.env.VITE_SENTRY_DSN as string | undefined;
  if (!dsn) {
    return;
  }

  try {
    const Sentry = await import('@sentry/react');
    Sentry.init({
      dsn,
      environment: import.meta.env.MODE,
      tracesSampleRate: Number(import.meta.env.VITE_SENTRY_TRACES_SAMPLE_RATE ?? 0),
    });
    enabled = true;
  } catch (error) {
    // Never let observability break app startup.
    console.warn('Sentry initialization failed:', error);
  }
}

export async function captureException(error: unknown): Promise<void> {
  if (!enabled) {
    return;
  }

  try {
    const Sentry = await import('@sentry/react');
    Sentry.captureException(error);
  } catch {
    /* ignore */
  }
}

export function isSentryEnabled(): boolean {
  return enabled;
}
