# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Jarmich** is a Delphi/Pascal VCL Windows application that manages multi-threaded synchronization and monitoring tasks for retail operations. The application runs multiple concurrent threads to handle various business processes including sales data synchronization, inventory management, ranking calculations, and camera-based people counting.

## Technology Stack

- **Language**: Object Pascal (Delphi)
- **Framework**: VCL (Visual Component Library)
- **IDE**: RAD Studio / Delphi (Project version 17.2)
- **Database**: Firebird (via DBX components - Data.DBXFirebird)
- **External Libraries**:
  - libcurl (libcurl.dll) - HTTP/network operations
  - Indy components (IdHTTP) - HTTP client operations
  - TNSNames component (UTnsNames.pas) - Database connection management
  - AutoActualizar (UAutoActualizar.pas) - Auto-update functionality

## Building and Running

### Build Configurations
- **Debug**: Win32/Debug configuration
- **Release**: Win32/Release configuration (default)

### Build Commands
To build the project using the Delphi command-line compiler:
```bash
# From project root
msbuild Jarmich.dproj /p:Config=Release /p:Platform=Win32
```

The compiled executable will be in: `Win32/Release/Jarmich.exe`

### Required Files for Execution
- `libcurl.dll` - Must be in the same directory as the executable
- `tnsnames.cfb` - Database connections configuration file
- `Jarmich_Icon.ico` / `Jarmich_Icon1.ico` - Application icons

### Log Files
The application generates log files in: `Win32/Release/LOGS/JARMICH/`
- Format: `jarmich20_DDMMYYYY.txt` or `jarmich_DDMMYYYY.txt`
- Logs track execution, errors, and synchronization activities

## Architecture

### Main Application (Umain.pas)
`Umain.pas` is the central controller that:
- Initializes and coordinates all background threads
- Manages a timer-based thread scheduler (`THilosTimer` - THilos: TTimer)
- Handles UI updates via memo controls for each thread's output
- Manages configuration through `Tconfiguracion` record
- Controls thread lifecycle with `TTarea` records tracking:
  - `clase`: Thread class identifier
  - `nombre`: Thread name
  - `intervalo`, `timeout`: Execution timing
  - `EnEjecucion`: Current execution state
  - `ProximaEjecucion`: Scheduled next run time
  - `activo`: Enable/disable state

### Thread Architecture
All worker threads inherit from `TThread` and follow a consistent pattern:

#### Core Thread Classes
1. **TTAcumulados** (UHiloAcumulados.pas) - Accumulated sales data processing
2. **TTSincronizacion** (UHiloSincro.pas) - Camera counting data synchronization
3. **TTResurtido** (UHiloDistribucion.pas) - Inventory restocking calculations
4. **TCamaraConteo** (UHiloCamara.pas) - Camera people counting
5. **TTProcesosCierre** (UHiloCierre.pas) - Daily closing processes
6. **TTSincronizacionEgresos** (UHiloSincroEgresos.pas) - Expense/withdrawal synchronization
7. **TTHiloCierrePeriodo** (UHiloCierrePeriodo.pas) - Period closing
8. **THRanking** (UTHRanking.pas) - Sales ranking calculations
9. **THRankingHoy** (UTHRankingHoy.pas) - Daily ranking
10. **THCampania** (UTHCampania.pas) - Campaign management
11. **THAgente** (UTHAgente.pas) - Agent/indicator synchronization
12. **THPagos** (UTHPagos.pas) - Payment processing
13. **TSincroAbasto** (UTSincroAbasto.pas) - Supply synchronization
14. **TTSincronizacionAcumEgr** (UHiloSincroAcumVentas.pas) - Accumulated sales sync

#### Thread Common Pattern
All threads typically have:
- `conexiones: TTnsNames` - Database connection manager
- `url`, `puerto`, `carpeta` - Remote endpoint configuration
- `mensaje`, `comentario` - Status message properties
- `Execute` procedure - Main thread execution logic
- Synchronization methods to update UI (e.g., `setSitio`, `InformarEstado`)

### Timer System
The main form uses multiple timers:
- **TIniciar** (TIniciarTimer) - Initialization timer on startup
- **THilos** (THilosTimer) - Primary thread scheduler that checks and launches threads based on their schedule
- **tmrVersion** (tmrVersionTimer) - Version checking/auto-update
- **timerCamara** (timerCamaraTimer) - Camera-specific operations

### Configuration Management
Configuration is loaded from database table `TCONFIGURACION` with records like:
- `ENDPOINT_SINCRO` - URL for indicator synchronization
- `SITIO_LOCAL` - Local site code identifier
- Various URL/port/folder configurations for different endpoints

### Database Tables
Key tables referenced in the code:
- **TINDIC_METAS** - Performance goals/targets (IM_* fields)
- **TINDIC_AVANCE** - Progress/advancement indicators (IA_* fields)
- **TSITIO** - Site/location configuration
- **TCONFIGURACION** - Application configuration
- **Camera counting tables** (CTDT_* fields) - Store demographic and traffic data

### Indicator Synchronization
The THAgente thread (UTHAgente.pas) handles synchronization of performance indicators:
- Reads from `TINDIC_METAS` and `TINDIC_AVANCE` tables
- Sends data to remote endpoint via HTTP POST
- Uses `IM_SINCRO` and `IA_SINCRO` fields to track sync status
- See `docs/README_SINCRO.md` for detailed synchronization documentation
- Setup requires running `docs/configuracion_sincro.sql`

## Development Practices

### Thread Safety
- All UI updates from threads must use `TThread.Synchronize`
- Example pattern from Umain.pas:
  ```pascal
  TThread.Synchronize(nil, procedure begin
    // UI update code here
  end);
  ```

### Error Handling
- Threads track errors in `error`, `errormsg`, or `strError` string fields
- Errors are logged to both memo controls and log files
- HTTP errors should be caught and logged without crashing the thread

### Database Connections
- Each thread maintains its own `conexiones: TTnsNames` object
- Connections are read from `tnsnames.cfb` file
- Always check connection status before executing queries
- Use transactions for multi-step database operations

### HTTP Communication
- Two primary methods: libcurl (curl.Lib, Curl.Interfaces) and Indy (IdHTTP)
- POST requests typically send data to PHP endpoints
- Always handle network exceptions and timeouts
- URL configurations stored in database or passed from main form

### Logging
- Use `addLogmain()` method to add entries to main memo
- Each thread has its own memo control for output
- Log file names use date format: `jarmich20_DDMMYYYY.txt`
- First log entry of the day creates new file

## File Organization

### Main Source Files
- `Jarmich.dpr` - Program entry point
- `Umain.pas` / `Umain.dfm` - Main form and controller
- `UHilo*.pas` - Thread unit files
- `UTH*.pas` - Thread helper/specialized units
- `UTS*.pas` - Synchronization-specific units

### Build Artifacts
- `Win32/Debug/` - Debug build output
- `Win32/Release/` - Release build output
- `*.dcu` files - Compiled units (can be ignored in version control)
- `*.identcache` - IDE cache file

### Documentation
- `docs/README_SINCRO.md` - Indicator synchronization documentation
- `docs/configuracion_sincro.sql` - Database setup for synchronization
- `docs/TINDIC_*.sql` - Table creation scripts
- `docs/avances.php` - Remote endpoint for indicator sync

## Common Tasks

### Adding a New Thread
1. Create new unit inheriting from `TThread` (follow pattern in existing UHilo*.pas files)
2. Add unit to uses clause in Jarmich.dpr
3. In Umain.pas:
   - Add thread variable declaration
   - Add memo control to PageControl for thread output
   - Create `TTarea` record entry in thread list
   - Initialize thread in `TIniciarTimer` or appropriate initialization location
   - Add thread management logic to `THilosTimer`

### Modifying Thread Schedule
- Update the `intervalo` field in the `TTarea` record
- Modify `ProximaEjecucion` calculation logic in `THilosTimer`

### Adding Configuration Parameter
1. Insert into `TCONFIGURACION` table
2. Load in initialization code (typically in `TIniciarTimer`)
3. Pass to relevant thread via public property

### Testing Database Queries
- Use Firebird tools (isql, FlameRobin) to test queries
- Connection strings are in `tnsnames.cfb`
- Test with actual data before implementing in threads
