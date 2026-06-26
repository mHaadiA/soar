import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function EndpointIdentity(props: ShellProps) {
  return <SocWorkspace {...props} title="Endpoint and Identity" subtitle="Endpoint coverage, identity telemetry, and endpoint posture from approved backend views." endpoint="wazuh-endpoint-visibility" grafanaHint="Endpoint visibility and identity threat" />;
}
