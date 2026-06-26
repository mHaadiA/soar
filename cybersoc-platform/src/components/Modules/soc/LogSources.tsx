import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function LogSources(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Log Sources"
      subtitle="Inventory and health of all onboarded telemetry sources."
      endpoint="log-sources"
      grafanaHint="Ingestion metrics"
    />
  );
}
