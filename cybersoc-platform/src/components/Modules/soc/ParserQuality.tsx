import { useEffect, useState } from 'react';
import type { ShellProps, SocEnvelope } from '../../../types';
import { api } from '../../../services/api';
import DataFreshnessBadge from '../../Soc/DataFreshnessBadge';
import EmptyState from '../../Soc/EmptyState';
import ErrorState from '../../Soc/ErrorState';
import GrafanaDrilldownButton from '../../Soc/GrafanaDrilldownButton';
import KpiCard from '../../Soc/KpiCard';
import PriorityQueueTable from '../../Soc/PriorityQueueTable';
import SourceProvenance from '../../Soc/SourceProvenance';
import WorkspaceShell from '../../Soc/WorkspaceShell';

type ParserSummary = {
  data_quality_score?: number;
  total_events_24h?: number;
  parsed_events_24h?: number;
  enriched_events_24h?: number;
  avg_parser_quality?: number;
  parser_regression_failed?: number;
  parser_regression_warnings?: number;
};

function readRows(data: Record<string, unknown>, key: string) {
  return (Array.isArray(data[key]) ? data[key] : []) as Array<Record<string, unknown>>;
}

export default function ParserQuality({ onOpenDrawer, onNavigate }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    void api.getSocParserQuality()
      .then((response) => {
        if (!active) {
          return;
        }
        setPayload(response as SocEnvelope<Record<string, unknown>>);
        setError('');
      })
      .catch((err) => {
        if (!active) {
          return;
        }
        setPayload(null);
        setError(err instanceof Error ? err.message : 'Parser quality data is unavailable.');
      });

    return () => {
      active = false;
    };
  }, []);

  const data = (payload?.data || {}) as Record<string, unknown>;
  const summary = ((data.summary && typeof data.summary === 'object' ? data.summary : {}) as ParserSummary);
  const bySource = readRows(data, 'bySource');
  const hardeningQueue = readRows(data, 'hardeningQueue');
  const regression = readRows(data, 'regression');

  const hasContent = Boolean(payload) && (bySource.length > 0 || hardeningQueue.length > 0 || regression.length > 0 || Object.keys(summary).length > 0);

  return (
    <WorkspaceShell
      title="Parser Quality"
      subtitle="Parser score, parsed versus total volume, regression visibility, hardening queue, and drilldowns by source."
    >
      {error ? <ErrorState message={error} /> : null}
      {!payload && !error ? <EmptyState title="Loading parser quality" detail="Fetching parser coverage and regression state from backend views." /> : null}
      {payload ? (
        <>
          <div className="flex flex-wrap items-center gap-3">
            <DataFreshnessBadge generatedAt={payload.generatedAt} freshnessMinutes={payload.dataFreshness?.eventFreshnessMinutes ?? null} />
            <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
              {payload.freshness.status}
            </span>
            <button
              className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:bg-white/10"
              onClick={() => onNavigate?.('data-quality')}
            >
              Open Data Quality
            </button>
          </div>

          <GrafanaDrilldownButton href="/grafana" label="Parser Quality Dashboard" />

          <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
            <KpiCard label="Quality Score" value={summary.data_quality_score ?? 'N/A'} detail="Latest parser quality score" />
            <KpiCard label="Events 24h" value={summary.total_events_24h ?? 'N/A'} detail="Raw events seen in the last 24h" />
            <KpiCard label="Parsed 24h" value={summary.parsed_events_24h ?? 'N/A'} detail="Successfully parsed events" />
            <KpiCard label="Regression Failures" value={summary.parser_regression_failed ?? 0} detail="Latest regression result" />
          </div>

          <div className="grid gap-6 xl:grid-cols-[1.25fr_0.75fr]">
            <div className="space-y-5">
              <PriorityQueueTable
                title="Parser Quality By Source"
                rows={bySource}
                onRowClick={(row) =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(row.source_name || row.source || row.vendor || 'Source parser quality'),
                    summary: 'Source parser quality, freshness, and field coverage.',
                    detail: `${String(row.parser_status || row.status || 'unknown')} • quality ${String(row.parser_quality || row.avg_parser_quality || 'N/A')}`,
                    module: 'parser-quality',
                    context: row as never
                  })
                }
              />
              <PriorityQueueTable
                title="Parser Hardening Queue"
                rows={hardeningQueue}
                onRowClick={(row) =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(row.source_name || row.parser_name || row.id || 'Hardening task'),
                    summary: 'Parser hardening action item.',
                    detail: `${String(row.status || 'open')} • ${String(row.owner || 'unassigned')}`,
                    module: 'parser-quality',
                    context: row as never
                  })
                }
              />
            </div>

            <div className="space-y-5">
              <PriorityQueueTable
                title="Regression Status"
                rows={regression}
                onRowClick={(row) =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(row.test_name || row.rule_name || row.id || 'Regression result'),
                    summary: 'Latest parser regression result.',
                    detail: `${String(row.status || 'unknown')} • ${String(row.updated_at || row.executed_at || '')}`,
                    module: 'parser-quality',
                    context: row as never
                  })
                }
              />
              <SourceProvenance sourceViews={payload.sourceViews} warnings={payload.freshness.warnings.length ? payload.freshness.warnings : payload.warnings} />
            </div>
          </div>

          {!hasContent ? (
            <EmptyState title="Parser quality returned no rows" detail="The endpoint is live, but parser-quality views are empty or not yet populated." />
          ) : null}
        </>
      ) : null}
    </WorkspaceShell>
  );
}
