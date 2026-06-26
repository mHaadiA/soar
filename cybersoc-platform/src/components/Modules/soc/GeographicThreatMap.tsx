import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function GeographicThreatMap(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Geographic Threat Map"
      subtitle="Real-time visualization of threat origins and targets."
      endpoint="geographic-threat-map"
    />
  );
}
