import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ThreatHeatMap(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Threat Heat Map"
      subtitle="Density analysis of security events across the infrastructure."
      endpoint="threat-heat-map"
    />
  );
}
