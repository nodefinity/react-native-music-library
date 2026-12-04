import MusicLibrary from './NativeMusicLibrary';
import { createMusicLibrary } from './createMusicLibrary';

export * from './NativeMusicLibrary';

const musicLibrary = createMusicLibrary(MusicLibrary);

export const {
  getTracksAsync,
  getAllTracksAsync,
  getTrackMetadataAsync,
  getTracksByAlbumAsync,
  getTracksByArtistAsync,
  getAllTracksByArtistAsync,
  getAlbumsAsync,
  getAllAlbumsAsync,
  getAlbumsByArtistAsync,
  getArtistsAsync,
  getAllArtistsAsync,
} = musicLibrary;

export default musicLibrary;
