import type {
  Spec,
  TrackOptions,
  AlbumOptions,
  ArtistOptions,
  TrackResult,
  AlbumResult,
  ArtistResult,
  TrackMetadata,
  PaginatedResult,
  Track,
  Album,
  Artist,
} from './NativeMusicLibrary';
import { getTrackOptions, getAlbumOptions, getArtistOptions } from './utils';

export function createMusicLibrary(nativeModule: Spec) {
  /**
   * Get all tracks from the music library.
   * @param trackOptions - The options for the query.
   * @returns A promise that resolves to a paginated result of tracks.
   */
  async function getTracksAsync(
    trackOptions: TrackOptions = {}
  ): Promise<TrackResult> {
    return nativeModule.getTracksAsync(getTrackOptions(trackOptions));
  }

  /**
   * Get every track from the music library by following all paginated results.
   * @param trackOptions - The options for the query. `first` is used as the page size.
   * @returns A promise that resolves to all matching tracks.
   */
  async function getAllTracksAsync(
    trackOptions: TrackOptions = {}
  ): Promise<Track[]> {
    return collectPaginatedItems(getTracksAsync, trackOptions);
  }

  /**
   * Get the metadata of a track.
   * @param trackId - The ID of the track.
   * @returns A promise that resolves to the metadata of the track.
   */
  function getTrackMetadataAsync(trackId: string): Promise<TrackMetadata> {
    return nativeModule.getTrackMetadataAsync(trackId);
  }

  /**
   * Get all tracks from a specific album.
   * @param albumId - The ID of the album.
   * @returns A promise that resolves to an array of tracks in the album.
   */
  function getTracksByAlbumAsync(albumId: string): Promise<Track[]> {
    return nativeModule.getTracksByAlbumAsync(albumId);
  }

  /**
   * Get all tracks from a specific artist with pagination.
   * @param artistId - The ID of the artist.
   * @param trackOptions - The options for the query (pagination, etc.).
   * @returns A promise that resolves to a paginated result of tracks by the artist.
   */
  async function getTracksByArtistAsync(
    artistId: string,
    trackOptions: TrackOptions = {}
  ): Promise<TrackResult> {
    return nativeModule.getTracksByArtistAsync(
      artistId,
      getTrackOptions(trackOptions)
    );
  }

  /**
   * Get every track from a specific artist by following all paginated results.
   * @param artistId - The ID of the artist.
   * @param trackOptions - The options for the query. `first` is used as the page size.
   * @returns A promise that resolves to all matching tracks by the artist.
   */
  async function getAllTracksByArtistAsync(
    artistId: string,
    trackOptions: TrackOptions = {}
  ): Promise<Track[]> {
    return collectPaginatedItems(
      (options) => getTracksByArtistAsync(artistId, options),
      trackOptions
    );
  }

  /**
   * Get all albums from the music library.
   * @param albumOptions - The options for the query.
   * @returns A promise that resolves to a paginated result of albums.
   */
  async function getAlbumsAsync(
    albumOptions: AlbumOptions = {}
  ): Promise<AlbumResult> {
    return nativeModule.getAlbumsAsync(getAlbumOptions(albumOptions));
  }

  /**
   * Get every album from the music library by following all paginated results.
   * @param albumOptions - The options for the query. `first` is used as the page size.
   * @returns A promise that resolves to all matching albums.
   */
  async function getAllAlbumsAsync(
    albumOptions: AlbumOptions = {}
  ): Promise<Album[]> {
    return collectPaginatedItems(getAlbumsAsync, albumOptions);
  }

  /**
   * Get all albums from a specific artist.
   * @param artistId - The ID of the artist.
   * @returns A promise that resolves to an array of albums by the artist.
   */
  function getAlbumsByArtistAsync(artistId: string): Promise<Album[]> {
    return nativeModule.getAlbumsByArtistAsync(artistId);
  }

  /**
   * Get all artists from the music library.
   * @param artistOptions - The options for the query.
   * @returns A promise that resolves to a paginated result of artists.
   */
  async function getArtistsAsync(
    artistOptions: ArtistOptions = {}
  ): Promise<ArtistResult> {
    return nativeModule.getArtistsAsync(getArtistOptions(artistOptions));
  }

  /**
   * Get every artist from the music library by following all paginated results.
   * @param artistOptions - The options for the query. `first` is used as the page size.
   * @returns A promise that resolves to all matching artists.
   */
  async function getAllArtistsAsync(
    artistOptions: ArtistOptions = {}
  ): Promise<Artist[]> {
    return collectPaginatedItems(getArtistsAsync, artistOptions);
  }

  return {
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
  };
}

async function collectPaginatedItems<T, TOptions extends { after?: string }>(
  loadPage: (options: TOptions) => Promise<PaginatedResult<T>>,
  options: TOptions
): Promise<T[]> {
  const items: T[] = [];
  const seenCursors = new Set<string>();
  let after = options.after;

  while (true) {
    const page = await loadPage({
      ...options,
      after,
    });

    items.push(...page.items);

    if (!page.hasNextPage) {
      return items;
    }

    if (!page.endCursor) {
      throw new Error('Pagination did not provide an end cursor.');
    }

    if (page.endCursor === after || seenCursors.has(page.endCursor)) {
      throw new Error('Pagination cursor did not advance.');
    }

    seenCursors.add(page.endCursor);
    after = page.endCursor;
  }
}
