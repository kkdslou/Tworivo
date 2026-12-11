'use strict';
const repo = 'kkdslou/Tworivo';
const assetNames = {
  linux: ['Tworivo-Linux-x86_64.AppImage', 'Tworivo-Linux-x64.tar.gz'],
  android: ['Tworivo-Android.apk'],
  windows: ['Tworivo-Setup.exe']
};
function selectRelease(releases, platform) {
  const suffix = platform === 'windows' ? '-preview' : '-' + platform + '-preview';
  const candidates = [];
  for (const release of releases) {
    if (release.draft || typeof release.tag_name !== 'string' || !Array.isArray(release.assets)) continue;
    const match = /^v(\d+)\.(\d+)\.(\d+)(?:-linux|-android)?-preview$/.exec(release.tag_name);
    if (!match || release.tag_name !== 'v' + match.slice(1).join('.') + suffix) continue;
    for (const asset of release.assets) {
      const rank = assetNames[platform].indexOf(asset.name);
      const expected = 'https://github.com/' + repo + '/releases/download/' + release.tag_name + '/' + asset.name;
      if (rank < 0 || asset.state !== 'uploaded' || asset.browser_download_url !== expected || !Number.isSafeInteger(asset.size) || asset.size <= 0) continue;
      candidates.push({version: match.slice(1).map(Number), asset, rank});
    }
  }
  candidates.sort((a,b) => b.version[0]-a.version[0] || b.version[1]-a.version[1] || b.version[2]-a.version[2] || a.rank-b.rank);
  return candidates[0];
}
function updateCard(platform, chosen) {
  if (!chosen) return;
  const card = document.querySelector('[data-platform="'+platform+'"]');
  const {asset,version} = chosen;
  const appImage = asset.name.endsWith('.AppImage');
  const format = platform === 'linux' ? (appImage ? 'AppImage' : 'tar.gz') : platform === 'android' ? 'APK' : 'EXE';
  card.querySelector('[data-meta]').textContent = 'V'+version.join('.')+' · '+format+' · '+(asset.size/1000000).toFixed(2)+' MB';
  const link = card.querySelector('[data-download]');
  link.href = asset.browser_download_url;
  link.textContent = 'Download '+(platform === 'linux' && !appImage ? 'Linux bundle' : format);
  if (platform === 'linux') card.querySelector('[data-detail]').textContent = appImage ? 'x86_64 AppImage. Allow execution before opening. Host dependencies may be required.' : 'AppImage is not published for this version. Native dependencies may be required.';
}
async function refreshReleases() {
  const status = document.getElementById('release-status');
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);
  try {
    const response = await fetch('https://api.github.com/repos/'+repo+'/releases?per_page=100', {headers:{Accept:'application/vnd.github+json'},signal:controller.signal});
    if (!response.ok) throw new Error('Release lookup unavailable');
    const releases = await response.json();
    if (!Array.isArray(releases)) throw new Error('Unexpected release data');
    for (const platform of Object.keys(assetNames)) updateCard(platform,selectRelease(releases,platform));
    status.textContent = 'Download links checked against GitHub Releases.';
  } catch {
    status.textContent = 'Live release check unavailable. Showing the last verified download links.';
  } finally { clearTimeout(timeout); }
}
if (typeof module !== 'undefined') module.exports = {selectRelease};
else refreshReleases();
