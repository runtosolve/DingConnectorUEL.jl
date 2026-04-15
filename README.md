# DingConnectorUEL

A Julia package for generating [ABAQUS](https://www.3ds.com/products/simulia/abaqus) User Element (UEL) input files that simulate cold-formed steel (CFS) screw-fastened sheathing connections using the Pinching4 hysteretic material model.

## Background

This package is built around the ABAQUS UEL developed by Chu Ding during his 2015 M.S. thesis at Virginia Tech:

> Ding, C. (2015). *Monotonic and Cyclic Simulation of Screw-Fastened Connections for Cold-Formed Steel Framing*. M.S. Thesis, Virginia Polytechnic Institute and State University, Blacksburg, VA. Advisor: Dr. Cristopher D. Moen.

### Motivation

Cold-formed steel (CFS) framing is used extensively in shear walls, floor diaphragms, and roof systems. Under seismic loading, the sequential failure of CFS-to-sheathing screw connections governs the overall shear wall response. Accurate simulation of these connections therefore requires a model that captures:

- **Pinching** — the characteristic "pinched" hysteresis loop shape arising from screw bearing and tilting in thin steel
- **Strength degradation** — progressive reduction of peak force capacity under repeated cycling
- **Stiffness degradation** — softening of the loading/unloading stiffness as damage accumulates
- **Bidirectional displacement** — the connector displacement trajectory under cyclic loading is bidirectional, requiring correct determination of sign

Prior ABAQUS approaches (e.g., SPRINGA elements) handled monotonic loading only. OpenSees modeled connections via `CoupledZeroLength` elements with the `Pinching4` material, but could not directly incorporate CFS member shell element behavior. The Ding UEL bridges this gap: it implements the OpenSees `Pinching4` material model as a Fortran UEL so that each physical screw can be represented as a single connector element inside a full shell-element ABAQUS model.

### The Pinching4 Model

`Pinching4` is a 1D hysteretic material originally written by Lowes et al. (2003) and implemented in OpenSees. Its multilinear backbone curve is defined separately for positive and negative loading branches (allowing asymmetric response), and its unloading/reloading behavior is governed by pinching paths whose shapes evolve with loading history. Strength and stiffness degradation accumulate according to a damage index:

```
δᵢ = γ₁(d_max)^γ₃ + γ₂(Eᵢ / E_monotonic)^γ₄  <  γ_lim
```

where `d_max` is the maximum normalized displacement reached and `Eᵢ` is the cumulative hysteretic energy. Separate degradation parameters govern unloading stiffness (`gK`), reloading stiffness (`gD`), and strength (`gF`).

The Ding UEL translates this OpenSees formulation into a Fortran UEL subroutine and adds a radial spring algorithm that correctly resolves the sign of connector displacement along the connector's line of action as it rotates during deformation — the key feature that makes the element suitable for both monotonic and cyclic shear wall analysis.

## Installation

This package is not yet registered. Install directly from source:

```julia
using Pkg
Pkg.develop(path = "/path/to/DingConnectorUEL")
```

### ABAQUS + Fortran Compiler Requirements

To compile and run the UEL, ABAQUS must be linked to a Fortran compiler. A known-working combination is:

- ABAQUS 6.13 or later
- Visual Studio 2012
- Intel Fortran Composer XE 2013 SP1

Install Visual Studio first, then Intel Fortran. Edit the ABAQUS launcher script (`abq6134.bat`) to call the compiler environment scripts before launching ABAQUS:

```bat
call "C:\Program Files (x86)\Microsoft Visual Studio 11.0\VC\vcvarsall.bat" x86_amd64
call "C:\Program Files (x86)\Intel\Composer XE 2013 SP1\bin\ifortvars.bat" intel64 vs2012
```

Run *Abaqus Verification* and confirm that the subroutine section reports **pass** before proceeding.

## Usage

The package provides two functions that together prepare the files needed to run a UEL-based ABAQUS analysis.

### Step 1 — Configure and write the Fortran UEL file

The UEL Fortran source file (`Ding_connector_UEL.f`) is bundled with the package. Before compiling, several parameters must be set. `write_ding_connector_uel_f_file` injects these values and writes a ready-to-compile `.f` file.

```julia
using DingConnectorUEL

save_path        = "/path/to/abaqus/job/"
filename         = "ding_uel.f"
uel_output_path  = "/path/to/uel/output/"   # directory where per-element .txt files are written
KPNT             = 3   # spring model: 3 = modified radial spring (recommended for cyclic)
KSEC             = 0   # secondary spring: 0 = disabled
KORIENT          = 1   # orientation: 1 = use element node ordering to define spring direction
KOUTPUT          = 1   # output: 1 = write per-increment output to text files

DingConnectorUEL.write_ding_connector_uel_f_file(
    save_path, filename, uel_output_path,
    KPNT, KSEC, KORIENT, KOUTPUT
)
```

| Parameter | Description |
|-----------|-------------|
| `uel_output_path` | Directory path where the UEL writes per-element output `.txt` files (one per element, named by element number) |
| `KPNT` | Spring model type: `1`/`2` = radial/coupled spring, `3` = modified radial spring, `4` = oriented spring pair, `5` = modified radial (alternate) |
| `KSEC` | Secondary spring flag (`0` = disabled) |
| `KORIENT` | Spring orientation flag (`1` = derive orientation from node coordinates) |
| `KOUTPUT` | Output flag: `1` = write force/displacement/stiffness/energy to text files each converged increment; `0` = no file output |

### Step 2 — Write the UEL property block for the ABAQUS input file

`write_inp_lines` formats the `*UEL property` block that assigns Pinching4 material parameters to a named element set. The 39 Pinching4 parameters plus DOF identifiers are passed as a named tuple.

```julia
using DingConnectorUEL

inputs = (
    d         = nothing,        # unused placeholder

    # --- Backbone curve: positive branch (displacement, force) ---
    strain1p  = 0.022,          # ePd1 — displacement at first positive backbone point
    strain2p  = 0.124,          # ePd2
    strain3p  = 0.462,          # ePd3
    strain4p  = 0.815,          # ePd4
    stress1p  = 0.192,          # ePf1 — force at first positive backbone point
    stress2p  = 0.384,          # ePf2
    stress3p  = 0.500,          # ePf3
    stress4p  = 0.049,          # ePf4

    # --- Backbone curve: negative branch (displacement, force) ---
    strain1n  = -0.022,         # eNd1
    strain2n  = -0.124,         # eNd2
    strain3n  = -0.462,         # eNd3
    strain4n  = -0.815,         # eNd4
    stress1n  = -0.192,         # eNf1
    stress2n  = -0.384,         # eNf2
    stress3n  = -0.500,         # eNf3
    stress4n  = -0.049,         # eNf4

    # --- Pinching path parameters ---
    rDispP    = 0.42,           # ratio of max. displacement at which reloading begins (positive)
    rForceP   = 0.01,           # ratio of backbone force at rDispP (positive)
    uForceP   = 0.001,          # ratio of backbone force at zero displacement during reloading (positive)
    rDispN    = 0.42,           # ratio of min. displacement at which reloading begins (negative)
    rForceN   = 0.01,           # ratio of backbone force at rDispN (negative)
    uForceN   = 0.001,          # ratio of backbone force at zero displacement during reloading (negative)

    # --- Unloading stiffness degradation ---
    gammaK1     = 0.0,
    gammaK2     = 0.0,
    gammaK3     = 0.0,
    gammaK4     = 0.0,
    gammaKLimit = 0.0,

    # --- Reloading stiffness degradation ---
    gammaD1     = 0.0,
    gammaD2     = 0.0,
    gammaD3     = 0.0,
    gammaD4     = 0.0,
    gammaDLimit = 0.0,

    # --- Strength degradation ---
    gammaF1     = 0.0,
    gammaF2     = 0.0,
    gammaF3     = 0.0,
    gammaF4     = 0.0,
    gammaFLimit = 1.0,

    gE          = 0.0,          # energy degradation parameter
    dmgtype     = "energy",     # damage type: "energy" or "cycle"
)

elset = "steel_to_osb_spr"
dof   = (1, 3)                  # active global DOFs: UX=1, UZ=3 (in-plane shear wall DOFs)

lines = DingConnectorUEL.write_inp_lines(elset, inputs, dof)
```

The returned `lines` vector can be appended to a larger ABAQUS `.inp` file. The output matches the `*UEL property` syntax required by ABAQUS:

```
*UEL property, elset = steel_to_osb_spr
 2.200000e-02,  1.240000e-01,  4.620000e-01,  8.150000e-01, ...
-2.200000e-02, -1.240000e-01, -4.620000e-01, -8.150000e-01, ...
 4.200000e-01,  1.000000e-02,  1.000000e-03,  4.200000e-01, ...
 ...
```

### Step 3 — Declare the UEL type in the ABAQUS input file

In addition to the property block, the following UEL element declaration must appear in the `.inp` file:

```
*User element, nodes=2, type=U101, properties=41, coordinates=3, variables=200
1, 3
```

- `nodes=2` — two-node connector element
- `type=U101` — ABAQUS UEL label (must start with `U`)
- `properties=41` — 41 properties total (39 Pinching4 parameters + `dmgType` + `DOF2`)
- `coordinates=3` — 3D analysis
- `variables=200` — solution-dependent state variable storage
- `1, 3` — active global DOFs (UX and UZ for in-plane shear wall)

Elements are then assigned to the UEL type in the usual way:

```
*Element, type=U101, elset=steel_to_osb_spr
1, 1, 101
```

## Pinching4 Parameter Reference

The 39 Pinching4 parameters passed to `write_inp_lines` follow the order expected by the UEL Fortran code:

```
ePd1, ePd2, ePd3, ePd4, ePf1, ePf2, ePf3, ePf4
eNd1, eNd2, eNd3, eNd4, eNf1, eNf2, eNf3, eNf4
rDispP, fForceP, uForceP, rDispN, fForceN, uForceN, gK1, gK2
gK3, gK4, gKLim, gD1, gD2, gD3, gD4, gDLim
gF1, gF2, gF3, gF4, gFLim, gE, dmgType, DOF1
DOF2
```

Parameters are calibrated from connection-level cyclic test data. Published calibrations for various CFS-to-sheathing combinations (OSB, steel ply) are available in:

- Peterman, K. and Schafer, B. (2013). *Hysteretic Shear Response of Cold-Formed Steel Stud-to-Sheathing Connections.* Johns Hopkins University.
- Bian, G. et al. (2014). OpenSees fastener-based shear wall models.

## UEL Output

When `KOUTPUT = 1`, the UEL writes a text file for each element to `uel_output_path`. Each converged increment appends one line containing (for the modified radial spring model, `KPNT=3`):

| Variable | Description |
|----------|-------------|
| `KINC` | Increment number |
| `TIME(2)` | Current analysis time |
| `SPR_DISP` | Connector deformation (along line of action) |
| `SPR_F` | Connector force |
| `SPR_K` | Connector tangent stiffness |
| `ENERGY(2)` | Connector strain energy |
| `SPR_SGN` | Sign of displacement (+1 or -1) |
| `SPR_COS_X`, `SPR_COS_Y` | Direction cosines of spring |
| `SPR_DISP_X`, `SPR_DISP_Y` | Displacement projections onto DOF1 and DOF2 |
| `SVARS(180)` | Yielding indicator (1 = yielding, 0 = not yielding) |
| `SVARS(181)`, `SVARS(182)` | Direction cosines at yielding increment |

Because ABAQUS calls the UEL at every iteration (not only converged increments), output files contain both converged and unconverged data. The last entry within each increment group is the converged result.

## References

- Ding, C. (2015). *Monotonic and Cyclic Simulation of Screw-Fastened Connections for Cold-Formed Steel Framing.* M.S. Thesis, Virginia Tech.
- Lowes, L., Mitra, N., and Altoontash, A. (2003). *A beam-column joint model for simulating the earthquake response of reinforced concrete frames.* PEER Report 2003/10.
- Mazzoni, S. et al. (2006). *OpenSees Command Language Manual.*
- Folz, B. and Filiatrault, A. (2000). CASHEW — *Cyclic Analysis of SHEar Walls.* CUREE.
- Peterman, K., Stehman, M., Buonopane, S., Nakata, N., Madsen, R., and Schafer, B. (2014). Seismic performance of full-scale cold-formed steel buildings. *10th U.S. National Conference on Earthquake Engineering.*

## License

See [LICENSE](LICENSE) for details.
