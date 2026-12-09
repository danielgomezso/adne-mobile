---
name: adne-visual-identity
description: Aplicar la identidad visual oficial de ADNE (Administrador de Notas de Estudiantes) al crear o modificar vistas, componentes, páginas y hojas de estilo de su plataforma web. Usar para decisiones de marca, tokens, tipografía, activos y UI de ADNE.
---

# Identidad visual de ADNE

Aplicar estas reglas a todo trabajo visual de ADNE. El nombre oficial es **ADNE — Administrador de Notas de Estudiantes**; no usar ADME. La plataforma gestiona y visualiza calificaciones estudiantiles con una identidad limpia, tecnológica, amigable, confiable y académica, de estética fresca y moderna.

## Aplicación

Antes de crear o modificar UI, leer esta skill y [assets/adne-tokens.css](assets/adne-tokens.css). Integrar los tokens en la hoja global o mapearlos a la configuración del sistema existente sin duplicar fuentes de verdad. Mantener las convenciones del framework del proyecto. No construir páginas adicionales por el solo hecho de invocar esta skill.

Los valores de marca y radios indicados son obligatorios. Los tokens de espaciado y escala tipográfica incluidos son una base recomendada, adaptable al contenido y al diseño responsive.

## Paleta oficial

| Token | Valor | Uso |
| --- | --- | --- |
| `--color-teal-deep` | `#033E44` | Encabezados, texto de alto contraste, navegación oscura, bordes estructurales y anillos del isotipo. |
| `--color-teal-mid` | `#09B5C8` | Fondos de botones primarios, subtítulos de marca, enlaces activos, hover y acentos medios, sujetos a las reglas de contraste. |
| `--color-cyan-bright` | `#27E0F5` | Destacados, insignias A+, indicadores activos, gráficos y detalles luminosos. |
| `--color-white` | `#FFFFFF` | Fondo claro, tarjetas y texto sobre teal profundo. |
| `--color-black` | `#000000` | Contrastes puntuales, sombras sutiles y trazos finos. |
| `--color-surface-muted` | `#F4FAFB` | Superficies secundarias claras sugeridas. |
| `--color-border-subtle` | `#E1F3F5` | Bordes sutiles sugeridos para tarjetas y tablas. |

No sustituir los colores oficiales por aproximaciones tomadas de píxeles de los PNG. No inventar otra paleta ni un modo oscuro completo sin que el alcance lo requiera.

## Tipografía

Importar Rubik desde Google Fonts con pesos 400, 500, 600 y 700 mediante el import incluido en los tokens, un enlace HTML equivalente o el cargador de fuentes del framework. Usar `'Rubik', sans-serif` en la interfaz y en los controles. Sus terminaciones redondeadas acompañan las curvas del emblema.

- Títulos y marca ADNE: peso 700 y `--color-teal-deep` en superficies claras.
- Subtítulos y bajada `ADMINISTRADOR DE NOTAS DE ESTUDIANTES`: peso 500 o 600, mayúsculas, `letter-spacing: 0.06em` y teal medio en la composición de marca, considerando el contraste descrito abajo.
- Cuerpo: peso 400; controles y etiquetas: 500 o 600.
- Tablas, notas, porcentajes y promedios: `font-variant-numeric: tabular-nums`. Alinear numéricos consistentemente y mantener unidades y precisión comprensibles.
- Mantener el texto de la interfaz como texto real. No reconstruir la tipografía de los logotipos raster con Rubik.

## Activos oficiales

Los tres PNG originales se incluyen en `assets/brand/` dentro de esta skill. En cada proyecto ADNE deben estar disponibles con estos nombres en `public/assets/brand/` (URL pública `/assets/brand/...`). Copiarlos si faltan; conservar los originales existentes si coinciden.

| Archivo | Composición | Contexto |
| --- | --- | --- |
| `adne-imagotipo.png` | Emblema circular A+ a la izquierda y ADNE con bajada a la derecha. | Hero de landing, inicio de sesión, registro y bienvenida. |
| `adne-isotipo.png` | Doble círculo teal profundo, A+ cyan y teal medio, detalles negros. | Favicon, ícono de pestaña, avatar del sistema y cabecera de sidebar colapsada. |
| `adne-logotipo.png` | ADNE y bajada tipográfica. | Navegación horizontal compacta y footer con altura limitada. |

Preservar proporciones con `height: auto` u `object-fit: contain`. No deformar, recolorear, redibujar, añadir efectos ni cortar el emblema o la bajada. Los archivos suministrados tienen fondo blanco y márgenes integrados: no asumir transparencia ni ocultarlos con filtros o mezcla de colores. Presentarlos sobre blanco; revisar su tamaño visible y legibilidad en espacios compactos. Cualquier variante optimizada debe conservar el original y responder a una solicitud concreta.

Para favicon usar `<link rel="icon" type="image/png" href="/assets/brand/adne-isotipo.png">`. Revisar legibilidad a tamaño de pestaña sin sustituirlo por un emblema inventado. Usar alt descriptivo cuando el logo comunique la identidad; usar alt vacío si es decorativo y el nombre ya está accesible al lado. Un enlace con solo logo debe tener nombre accesible.

## Componentes y geometría

- Tarjetas y modales: radio 12px, superficie blanca, borde sutil y sombra discreta cuando aporte jerarquía.
- Botones e inputs: radio 8px. Botón primario teal medio con texto teal profundo; hover puede usar cyan con texto teal profundo. Navegación oscura: teal profundo con texto blanco.
- Badges de notas: radio 9999px. Excelencia A+: fondo cyan, texto teal profundo; no asignar excelencia a una nota sin conocer la escala académica.
- Inputs: etiquetas persistentes, errores textuales y foco visible. Los bordes sutiles son decorativos; usar bordes más contrastados cuando sean necesarios para identificar un control.
- Tablas: encabezados claros, filas legibles, números tabulares y adaptación a pantallas pequeñas sin ocultar información esencial.
- Indicadores activos, gráficos y estados: combinar color con texto, forma o icono. No inventar umbrales de aprobación ni significados académicos para colores.
- Conservar jerarquía visual, espacios consistentes y tamaños legibles en móvil y escritorio.

## Contraste y accesibilidad

Nunca usar cyan brillante como texto sobre blanco. Reservarlo para fondos, bordes, iconos y texto sobre teal profundo. Sobre blanco, el texto principal es teal profundo. El teal medio solicitado para acentos tipográficos grandes requiere atención: tampoco alcanza por sí solo 3:1 sobre blanco, por lo que aumentar el tamaño no resuelve el contraste.

Para texto funcional, priorizar teal profundo sobre blanco o ubicar teal medio sobre teal profundo; conservar teal medio como fondo o detalle de acento. La bajada de los activos oficiales se conserva intacta como parte del logo. No trasladar esa excepción de marca a instrucciones, enlaces, encabezados informativos ni etiquetas de controles.

Verificar al menos 4.5:1 en texto normal, 3:1 en texto grande y 3:1 en indicadores esenciales y límites necesarios de controles. Cyan y teal medio sobre blanco no deben ser la única señal visual esencial. Usar foco teal profundo en superficies claras y foco cyan o blanco en superficies oscuras. No depender solo del color para comunicar estados.

## Código y revisión

Generar estilos limpios, modulares y sin comentarios innecesarios. Referenciar variables semánticas o tokens de configuración; no dispersar valores hexadecimales, radios y fuentes por los componentes.

Antes de entregar UI de ADNE, comprobar los activos según contexto, Rubik y sus pesos, colores, radios, alineación numérica, contraste, foco, legibilidad y comportamiento responsive. Informar las comprobaciones realizadas y cualquier limitación real. Esta skill es la referencia obligatoria para futuras vistas, componentes, hojas de estilo y páginas de ADNE, salvo cambios explícitos del usuario.
