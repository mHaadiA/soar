import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ThreatIntelWorkspace(props: ShellProps) {
  return <SocWorkspace {...props} title="Threat Intelligence and IOC Lifecycle" subtitle="IOC inventory, matches, TI feed health, and blocklist lifecycle." endpoint="threat-intelligence" grafanaHint="Threat intelligence" />;
}
