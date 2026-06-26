import type { ShellProps } from '../../../types';
import SocWorkspace from './SocWorkspace';

export default function ThreatIntelligence(props: ShellProps) {
  return (
    <SocWorkspace
      {...props}
      title="Threat Intelligence"
      subtitle="IOC inventory, matches, and external feed health."
      endpoint="threat-intelligence"
    />
  );
}
