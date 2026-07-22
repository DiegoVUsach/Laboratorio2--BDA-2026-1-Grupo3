# API Geoespacial Lab 2 — referencia para el frontend

Todos los endpoints de GeoJSON devuelven un FeatureCollection listo para pintar en Leaflet
(`L.geoJSON(data)`). Los que reciben coordenadas esperan lon/lat (GPS, EPSG:4326) o x/y
(mundo virtual, planar).

## Mapas (GeoJSON)
| Endpoint | Uso en el front |
|---|---|
| `GET /api/geo/clanes/heatmap` | Pintar todos los clanes; `properties.peso` = DKP (intensidad del heatmap). |
| `GET /api/geo/clanes/cercanos?lon&lat&limit` | Con la geolocalización del navegador, marcar los clanes más cercanos; `properties.distancia_m`. |
| `GET /api/geo/regiones` | Dibujar los polígonos de regiones del mundo virtual. |
| `GET /api/geo/clanes/{id}/sedes-poder` | Marcadores del historial de transferencias de mando. |

## Datos tabulares (JSON)
| Endpoint | Devuelve |
|---|---|
| `GET /api/geo/raids/{id}/elegibles-botin` | `[{id_personaje, nombre_personaje, distancia}]` dentro de 50u del boss. |
| `GET /api/geo/raids/{id}/healers-region` | `[{id_personaje, nombre_personaje, region}]`. |

## Acciones (POST/PUT)
| Endpoint | Body |
|---|---|
| `POST /api/geo/items/repartir-proximidad` | `{ idBotin, idPersonaje }` (solo GM; valida radio 50). |
| `PUT /api/geo/clanes/{id}/ubicacion` | `{ lon, lat, x, y }` |
| `PUT /api/geo/raids/{id}/geo` | `{ lon, lat, bossX, bossY }` |
| `PUT /api/geo/inscripciones/{id}/posicion` | `{ x, y }` |

## Sugerencia de librería de mapa
`npm i leaflet` y en el componente:
```js
import L from 'leaflet';
import 'leaflet/dist/leaflet.css';
const map = L.map('map').setView([-33.45, -70.66], 12);
L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png').addTo(map);
const gj = await fetch('/api/geo/clanes/heatmap').then(r => r.json());
L.geoJSON(gj).addTo(map);
```
