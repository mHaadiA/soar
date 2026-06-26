import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function NetworkTopology(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Network Topology"
      subtitle="Visual mapping of network assets and traffic flows."
      endpoint="network-topology"
    />
  );
}
