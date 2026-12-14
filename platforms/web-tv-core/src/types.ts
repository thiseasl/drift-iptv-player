export type ContentType = "TV" | "MOVIE" | "SERIES";

export interface PlaylistChannel {
  readonly id: string;
  readonly name: string;
  readonly logoUrl: string | null;
  readonly groupTitle: string | null;
  readonly streamUrl: string;
  readonly epgChannelId: string | null;
  readonly type: ContentType;
}

export interface XtreamCredentials {
  readonly host: string;
  readonly username: string;
  readonly password: string;
}

export type XtreamStreamKind = "live" | "movie" | "series";
