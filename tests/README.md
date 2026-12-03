# Tests

Run `addpath("tests"); results = runSmokeTests;` from the repository root.
The suites cover scientific kernels, four optimizer contracts/reproducibility,
configuration/domain/chunk recovery, and revised paper workflow behavior.

`optimization/testRevisedStudy.m` adds overlapping-anchor matching, shared physical
IDs and 100-km masks, visibility-based polar proxy selection, reproducible uniform
global benchmarks and a complete small study. Its flat test DEM, two-body
propagation, chunked visibility, on-demand Jacobians, covariance objective,
ABC selection, noisy EKFs and PNG/PDF exports exercise the real pipeline with
small settings. The fixture's small grid/population/arc/budgets do not validate
production scientific conclusions. Temporary products are cleaned up.

The revised CLPS-only plan regression verifies the pinned original centers,
revised DEM path and all four solver cases. A second regression verifies that
copy-on-write terrain updates preserve global candidate IDs, frozen priors and
unchanged original chunk data. Run the PowerShell launcher routing and
failure test independently with `./tests/batch/testClpsRevisedDemLauncher.ps1`
(no MATLAB required).

GA/PSO/SURROGATE tests require Global Optimization Toolbox; parallel ABC uses
Parallel Computing Toolbox when available. Workflow graphics use boxchart and
exportgraphics. Full database construction uses Optimization Toolbox for IOD.

`runIntegrationTests(["dem","database","terrain","estimation"])` retains
local-DEM/database, chunk scalability, terrain visibility and noisy IOD/EKF
checks. Supply local data/results explicitly. The `campaign` group retains
real-database optimizer/shared-pool checks and is excluded from smoke testing.
Historical fixed FE settings in tests are regression fixtures, not convergence
findings. Refinement and old manuscript plotting suites remain in archive/tests.
Use explicit runners rather than recursive discovery across the repository.

Run the local-data CLPS elevation diagnostic in MATLAB with
`addpath("tests/database"); report=checkRevisedClpsDem;`. It reports changes
inside the three original 100-km search disks and displays one maximized figure
per site, with PNGs and a summary CSV in `results/clps_dem_comparison`. The
data-free `testClpsDemElevations.m` regression is included in the smoke suite.
