import WebMusicLibrary from './NativeMusicLibrary.web';
import { createMusicLibrary } from './createMusicLibrary';

export type {
  TrackSortByKey,
  AlbumSortByKey,
  ArtistSortByKey,
  SortByValue,
  InternalSortByValue,
  MusicLibraryErrorCode,
  MusicLibraryError,
  BaseOptions,
  TrackOptions,
  AlbumOptions,
  ArtistOptions,
  InternalTrackOptions,
  InternalAlbumOptions,
  InternalArtistOptions,
  PaginatedResult,
  Track,
  TrackMetadata,
  Album,
  Artist,
  TrackResult,
  AlbumResult,
  ArtistResult,
  ArtistWithAlbumsAndTracks,
  Spec,
} from './NativeMusicLibrary';
export {
  TrackSortByObject,
  AlbumSortByObject,
  ArtistSortByObject,
} from './constants';

const musicLibrary = createMusicLibrary(WebMusicLibrary);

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
