// Link alla canzone originale: solo fonti ufficiali.
// - Apple Music: iTunes Search API (gratuita, senza chiave) → trackViewUrl
// - YouTube Music e Spotify: URL di ricerca con titolo + artista
// - YouTube (facoltativo): video ufficiale via YouTube Data API, solo dal canale
//   dell'artista, dal suo canale "- Topic" o VEVO.

export function normalize(s) {
  return (s || '')
    .normalize('NFD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/\s*[([][^)\]]*[)\]]/g, '') // (Remastered 2011), [Live]
    .replace(/\s+-\s+.*(remaster|version|live|edit|mix|mono|stereo).*$/i, '')
    .replace(/&/g, 'and')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

const AVOID = /\b(karaoke|tribute|cover|instrumental|live|remix|made famous|in the style)\b/i;

export function pickItunesTrack(results, title, artist) {
  const t = normalize(title);
  const a = normalize(artist);
  const scored = results
    .filter((r) => r.kind === 'song' && r.trackViewUrl)
    .map((r) => {
      const rt = normalize(r.trackName);
      const ra = normalize(r.artistName);
      let score = 0;
      if (ra === a) score += 50;
      else if (ra.includes(a) || a.includes(ra)) score += 25;
      else return null;
      if (rt === t) score += 40;
      else if (rt.startsWith(t)) score += 20;
      else return null;
      if (AVOID.test(`${r.trackName} ${r.collectionName}`)) score -= 30;
      if (/greatest hits|best of|collection|anthology/i.test(r.collectionName || '')) score -= 5;
      return { r, score, date: r.releaseDate || '9999' };
    })
    .filter(Boolean)
    .sort((x, y) => y.score - x.score || x.date.localeCompare(y.date));
  return scored[0]?.r || null;
}

export async function appleMusicLink(title, artist) {
  const params = new URLSearchParams({
    term: `${artist} ${title}`,
    entity: 'song',
    media: 'music',
    country: 'IT',
    limit: '25',
  });
  const res = await fetch(`https://itunes.apple.com/search?${params}`);
  if (!res.ok) throw new Error(`iTunes Search API ${res.status}`);
  const { results } = await res.json();
  const track = pickItunesTrack(results, title, artist);
  if (!track) return null;
  const url = new URL(track.trackViewUrl);
  url.searchParams.delete('uo');
  return {
    url: url.toString(),
    trackName: track.trackName,
    artistName: track.artistName,
    album: track.collectionName,
    releaseYear: track.releaseDate ? Number(track.releaseDate.slice(0, 4)) : null,
  };
}

export function searchLinks(title, artist) {
  const q = `${title} ${artist}`;
  return {
    youtubeMusic: `https://music.youtube.com/search?q=${encodeURIComponent(q)}`,
    spotify: `https://open.spotify.com/search/${encodeURIComponent(q)}`,
  };
}

function isOfficialChannel(channelTitle, artist) {
  const c = normalize(channelTitle).replace(/ /g, '');
  const a = normalize(artist).replace(/ /g, '');
  return c === a || c === `${a}topic` || c === `${a}vevo` || c === `${a}official`;
}

export async function youtubeOfficialVideo(apiKey, title, artist) {
  if (!apiKey) return null;
  const params = new URLSearchParams({
    part: 'snippet',
    type: 'video',
    videoCategoryId: '10',
    maxResults: '15',
    q: `${artist} ${title}`,
    key: apiKey,
  });
  const res = await fetch(`https://www.googleapis.com/youtube/v3/search?${params}`);
  if (!res.ok) throw new Error(`YouTube Data API ${res.status}: ${(await res.text()).slice(0, 300)}`);
  const { items = [] } = await res.json();
  const t = normalize(title);
  const hit = items.find(
    (it) => isOfficialChannel(it.snippet.channelTitle, artist) && normalize(it.snippet.title).includes(t),
  );
  if (!hit) return null;
  return {
    url: `https://www.youtube.com/watch?v=${hit.id.videoId}`,
    channel: hit.snippet.channelTitle,
    videoTitle: hit.snippet.title,
  };
}

/** Tutti i link per una canzone. `youtube` è il video ufficiale se trovato, altrimenti la ricerca su YouTube Music. */
export async function findSongLinks(title, artist, youtubeApiKey) {
  const [apple, yt] = await Promise.all([
    appleMusicLink(title, artist).catch((e) => ({ error: e.message })),
    youtubeOfficialVideo(youtubeApiKey, title, artist).catch((e) => ({ error: e.message })),
  ]);
  const search = searchLinks(title, artist);
  return {
    apple: apple?.url || null,
    youtube: yt?.url || search.youtubeMusic,
    spotify: search.spotify,
    details: { apple, youtube: yt, search },
  };
}
