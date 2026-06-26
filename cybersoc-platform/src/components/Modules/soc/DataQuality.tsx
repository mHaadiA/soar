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

type DataQualitySummary = {
  data_quality_score?: number;
  total_events_24h?: number;
  parsed_events_24h?: number;
  enriched_events_24h?: number;
  avg_parser_quality?: number;
  parser_regression_warnings?: number;
};

function readRows(data: Record<string, unknown>, key: string) {
  return (Array.isArray(data[key]) ? data[key] : []) as Array<Record<string, unknown>>;
}

export default function DataQuality({ onOpenDrawer, onNavigate }: ShellProps) {
  const [payload, setPayload] = useState<SocEnvelope<Record<string, unknown>> | null>(null);
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    void api.getSocDataQuality()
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
        setError(err instanceof Error ? err.message : 'Data quality is unavailable.');
      });

    return () => {
      active = false;
    };
  }, []);

  const data = (payload?.data || {}) as Record<string, unknown>;
  const summary = ((data.summary && typeof data.summary === 'object' ? data.summary : {}) as DataQualitySummary);
  const bySource = readRows(data, 'bySource');
  const byParser = readRows(data, 'byParser');
  const hasContent = Boolean(payload) && (bySource.length > 0 || byParser.length > 0 || Object.keys(summary).length > 0);

  return (
    <WorkspaceShell
      title="Data Quality"
      subtitle="Field completeness, normalization coverage, parser quality, and missing-field drilldowns by source and parser."
    >
      {error ? <ErrorState message={error} /> : null}
      {!payload && !error ? <EmptyState title="Loading data quality" detail="Fetching source completeness and parser-quality views." /> : null}
      {payload ? (
        <>
          <div className="flex flex-wrap items-center gap-3">
            <DataFreshnessBadge generatedAt={payload.generatedAt} freshnessMinutes={payload.dataFreshness?.eventFreshnessMinutes ?? null} />
            <span className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300">
              {payload.freshness.status}
            </span>
            <button
              className="rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs uppercase tracking-[0.18em] text-slate-300 transition hover:bg-white/10"
              onClick={() => onNavigate?.('parser-quality')}
            >
              Open Parser Quality
            </button>
          </div>

          <GrafanaDrilldownButton href="/grafana" label="Data Quality Dashboard" />

          <div className="grid gap-4 md:grid-cols-2 xl:grid-cols-4">
            <KpiCard label="Quality Score" value={summary.data_quality_score ?? 'N/A'} detail="Latest data quality score" />
            <KpiCard label="Parsed Events" value={summary.parsed_events_24h ?? 'N/A'} detail="Events with successful parsing" />
            <KpiCard label="Enriched Events" value={summary.enriched_events_24h ?? 'N/A'} detail="Events enriched with downstream context" />
            <KpiCard label="Parser Warnings" value={summary.parser_regression_warnings ?? 0} detail="Latest regression warning count" />
          </div>

          <div className="grid gap-6 xl:grid-cols-[1.25fr_0.75fr]">
            <div className="space-y-5">
              <PriorityQueueTable
                title="Quality By Source"
                rows={bySource}
                onRowClick={(row) =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(row.source_name || row.source || row.vendor || 'Source quality'),
                    summary: 'Source completeness, freshness, and normalization coverage.',
                    detail: `${String(row.parser_status || row.status || 'unknown')} • completeness ${String(row.data_quality_score || row.parser_quality || 'N/A')}`,
                    module: 'data-quality',
                    context: row as never
                  })
                }
              />
              <PriorityQueueTable
                title="Quality By Parser"
                rows={byParser}
                onRowClick={(row) =>
                  onOpenDrawer?.({
                    kind: 'packet',
                    title: String(row.parser_name || row.source_type || row.id || 'Parser quality'),
                    summary: 'Parser-level completeness and normalization coverage.',
                    detail: `${String(row.status || row.parser_status || 'unknown')} • score ${String(row.data_quality_score || row.avg_parser_quality || 'N/A')}`,
                    module: 'data-quality',
                    context: row as never
                  })
                }
              />
            </div>

            <SourceProvenance sourceViews={payload.sourceViews} warnings={payload.freshness.warnings.length ? payload.freshness.warnings : payload.warnings} />
          </div>

          {!hasContent ? (
            <EmptyState title="Data quality returned no rows" detail="The endpoint is live, but data-quality views are empty or not yet populated." />
          ) : null}
        </>
      ) : null}
    </WorkspaceShell>
  );
}
