using DingConnectorUEL, Serialization, Pinching4Model


inputs = deserialize(joinpath(@__DIR__, "F18-PF-3-8-C1_Monotonic"))
elset = "UEL_PAF"
dof = (1, 3)
lines = DingConnectorUEL.write_inp_lines(elset, inputs, dof)