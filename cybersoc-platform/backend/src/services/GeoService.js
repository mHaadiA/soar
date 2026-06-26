const fs = require('fs');
const net = require('net');

class GeoService {
  constructor() {
    this.mmdbPath = process.env.GEOIP_MMDB || [
      '/opt/siem-soar/runtime/geo/GeoLite2-City.mmdb',
      '/usr/share/GeoIP/GeoLite2-City.mmdb'
    ].find((candidate) => fs.existsSync(candidate)) || null;
  }

  getLocation(ip) {
    if (!ip || net.isIP(ip) === 0) {
      return { status: 'invalid_ip', reason: 'Input is not a valid IP address' };
    }

    if (
      ip === '127.0.0.1' ||
      ip === '::1' ||
      ip.startsWith('10.') ||
      ip.startsWith('192.168.') ||
      /^172\.(1[6-9]|2\d|3[0-1])\./.test(ip)
    ) {
      return { status: 'internal', scope: 'private', reason: 'Private IPs are labelled internal and are not geolocation failures' };
    }

    if (!this.mmdbPath || !fs.existsSync(this.mmdbPath)) {
      return { status: 'not_configured', reason: 'GeoIP MMDB is not configured or mounted' };
    }

    return { status: 'not_configured', reason: 'geoip2 reader package is not installed in this backend image' };
  }
}
module.exports = GeoService;
