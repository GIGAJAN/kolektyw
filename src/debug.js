// Debug switches, read from the address: add ?debug to the URL to turn them on.
//   ?debug               shows the top-right skip button (cellar <-> raid)
//   ?debug&scene=depot   starts you straight in that raid location (its id from src/raid/locations.js)
const params = new URLSearchParams(location.search);

export const DEBUG = params.has('debug');
export const DEBUG_SCENE = DEBUG ? params.get('scene') : null;
