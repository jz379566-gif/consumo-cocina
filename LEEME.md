# Consumo de cocina: guía de instalación

App web para anotar desde el teléfono lo que se gasta cada día en la cocina (kg, g, unidades, litros, ml), separado por menú **vegano, vegetariano y normal**. El jefe ve todo en vivo desde su computador o celular, con su propio usuario. No necesita Claude ni ninguna otra app.

- **Base de datos:** Supabase (PostgreSQL), plan gratuito.
- **Página web:** GitHub Pages (gratis), con un link del tipo `https://tu-usuario.github.io/consumo-cocina/`.
- **Costo:** $0 con los planes gratuitos.

## Archivos

| Archivo | Qué es |
|---|---|
| `index.html` | La app completa (registro y reporte del jefe) |
| `config.js` | **El único archivo que hay que editar**: datos de conexión a Supabase |
| `supabase/schema.sql` | Crea las tablas y las reglas de seguridad |
| `manifest.webmanifest`, `sw.js`, `icons/` | Permiten instalar la app en el teléfono como si fuera una aplicación |

---

## Paso 1. Crear la base de datos (unos 10 minutos)

1. Entra a <https://supabase.com>, crea una cuenta gratis y luego **New project**.
   - Nombre: `consumo-cocina`
   - Guarda la contraseña de la base de datos en un lugar seguro.
   - Región: **South America (São Paulo)**, la más cercana a Chile.
2. Cuando el proyecto esté listo, ve a **SQL Editor → New query**, pega **todo** el contenido de `supabase/schema.sql` y presiona **Run**. Debe decir *Success*.
3. Recomendado: ve a **Authentication → Sign In / Providers → Email** y desactiva **"Allow new users to sign up"**. Así solo tú creas las cuentas. Aunque alguien lograra registrarse, su cuenta queda como *pendiente* y no ve nada.

## Paso 2. Crear las cuentas (tú, los cocineros y el jefe)

1. Ve a **Authentication → Users → Add user → Create new user**.
2. Escribe el correo y una contraseña, y marca **Auto Confirm User**.
3. Repite para cada persona. También puedes crear **una sola cuenta compartida** para la cocina (por ejemplo `cocina@tuempresa.cl`): cada cocinero escribe su nombre en el campo *Responsable* al registrar.
4. Activa las cuentas con su rol. Ve a **SQL Editor**, cambia los correos y nombres en este ejemplo y ejecútalo:

```sql
-- Cocineros: registran y ven reportes
update public.perfiles set rol = 'cocina', nombre = 'Jorge' where email = 'jorge@correo.cl';

-- Jefe: ve todo, y además puede editar o borrar cualquier registro
update public.perfiles set rol = 'jefe', nombre = 'Jefe de cocina' where email = 'jefe@correo.cl';

-- Revisar cómo quedaron
select email, nombre, rol from public.perfiles order by rol;
```

Para quitarle el acceso a alguien: `update public.perfiles set rol = 'pendiente' where email = '...';`

## Paso 3. Conectar la app con tu base de datos

1. En Supabase ve a **Project Settings → API**, o al botón **Connect** del proyecto.
2. Copia la **Project URL** y la **anon public key** (en proyectos nuevos se llama *publishable key*).
3. Abre `config.js` y pega los dos datos:

```js
window.COCINA_CONFIG = {
  supabaseUrl: "https://abcdefgh.supabase.co",
  supabaseAnonKey: "eyJhbGciOi...",   // o "sb_publishable_..."
  nombreCocina: "Consumo de cocina"
};
```

> La clave *anon/publishable* puede ir en la página sin problema: la seguridad la ponen las reglas de `schema.sql`. **Nunca** pongas la clave `service_role` ni la *secret key*.

## Paso 4. Publicar la página con GitHub Pages

1. En GitHub, crea un repositorio nuevo, **público**, llamado por ejemplo `consumo-cocina`.
2. Sube todos los archivos de esta carpeta, manteniendo las carpetas `icons/` y `supabase/`. Puedes usar **Add file → Upload files** o `git push`.
3. Ve a **Settings → Pages**. En *Source* elige **Deploy from a branch**, rama `main`, carpeta `/ (root)`, y guarda.
4. En uno o dos minutos te aparece el link: `https://TU-USUARIO.github.io/consumo-cocina/`.

**Otra opción sin GitHub:** entra a <https://app.netlify.com/drop> y arrastra la carpeta completa. Te entrega un link al instante.

## Paso 5. Instalarla en los teléfonos

Abre el link y entra con tu correo y contraseña. La sesión queda guardada en el teléfono.

- **Android (Chrome):** menú ⋮ → **Agregar a la pantalla principal** (o **Instalar app**).
- **iPhone (Safari):** botón Compartir → **Agregar a inicio**.

Queda un ícono en el teléfono como si fuera una app.

---

## Cómo se usa

**Cocina (pestaña Registrar):** eliges el menú (Vegano, Vegetariano o Normal), el insumo, la cantidad y la unidad, y tocas **Guardar**. El tipo de insumo y la unidad se completan solos con lo que usaste antes. Abajo aparece todo lo del día, con totales por menú. Cada persona puede editar o borrar solo lo que registró ella.

**Jefe (pestaña Reporte del jefe):** se abre directo en el reporte y se actualiza solo cuando alguien registra algo.
- Puede ver hoy, ayer, la semana, el mes, el mes anterior o elegir fechas, y filtrar por menú, tipo o insumo.
- Ve los totales por menú, un ranking de lo que más se gastó y una tabla por insumo, en la que los gramos se suman como kilos y los ml como litros.
- Con **Copiar resumen** o **Enviar por WhatsApp** obtiene el texto listo para mandar.
- Con **Descargar para Excel (CSV)** baja el archivo; se abre con doble clic en Excel.

## Bueno saber

- **Necesita internet** para guardar. Si se corta la señal, lo que escribiste queda en el formulario y lo guardas cuando vuelva.
- **Plan gratuito de Supabase:** el proyecto se pausa si pasa alrededor de una semana sin uso. Con uso diario no pasa. Si se pausa, lo reactivas con un botón en el panel de Supabase y no se pierde nada.
- **Respaldo:** descarga cada mes el CSV desde el reporte.
- **Espacio:** el plan gratis tiene 500 MB, suficiente para muchos años de registros.

## Problemas comunes

| Qué ves | Qué hacer |
|---|---|
| "Falta configurar la base de datos" | Revisa `config.js` (paso 3) y vuelve a subir ese archivo |
| "Correo o contraseña incorrectos" | Revisa el usuario en Authentication → Users; ahí puedes cambiarle la contraseña |
| "Tu cuenta aún no está activada" | Ejecuta el `update ... set rol = 'cocina'` del paso 2 para ese correo |
| "No tienes permiso para hacer esto" | Un cocinero intentó editar o borrar el registro de otra persona; solo el jefe puede hacerlo |
| El jefe no ve los cambios al instante | Se actualiza igual cada minuto. Para que sea instantáneo, revisa en **Database → Publications → supabase_realtime** que esté marcada la tabla `registros` |
