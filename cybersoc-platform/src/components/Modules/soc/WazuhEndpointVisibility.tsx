import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function WazuhEndpointVisibility(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Wazuh Endpoint Visibility"
      subtitle="Agent health, inventory, and endpoint-specific alerts."
      endpoint="wazuh-endpoint-visibility"
      grafanaHint="Wazuh dashboard"
    />
  );
}
