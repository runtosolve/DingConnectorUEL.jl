module DingConnectorUEL

using ReadWriteFind, Printf

function write_ding_connector_uel_f_file(save_path, filename, uel_output_path, KPNT, KSEC, KORIENT, KOUTPUT)
    
    function_file_source = joinpath(@__DIR__, "assets/DING_connector_UEL.f")

    lines = ReadWriteFind.read_text_file(function_file_source)

    target_string = "PARAMETER (FILEPATH"
    index = ReadWriteFind.find_target_line_in_text_file(target_string, lines)
    lines[index] = "      PARAMETER (FILEPATH = '$uel_output_path')"

    target_string = "KPNT = 3"
    index = ReadWriteFind.find_target_line_in_text_file(target_string, lines)
    lines[index] = @sprintf"      KPNT = %s" string(KPNT)

    target_string = "KSEC = 0"
    index = ReadWriteFind.find_target_line_in_text_file(target_string, lines)
    lines[index] = @sprintf"      KSEC = %s" string(KSEC)

    target_string = "KORIENT = 1"
    index = ReadWriteFind.find_target_line_in_text_file(target_string, lines)
    lines[index] = @sprintf"      KORIENT = %s" string(KORIENT)

    target_string = "KOUTPUT = 1"
    index = ReadWriteFind.find_target_line_in_text_file(target_string, lines)
    lines[index] = @sprintf"      KOUTPUT = %s" string(KOUTPUT)

    save_filename = joinpath(save_path, filename)
    ReadWriteFind.write_file(save_filename, lines)

end




function write_inp_lines(elset, inputs, dof)

    (; d,        # Displacement/strain history
    dmgtype,  
    strain1p,
    strain2p,
    strain3p,
    strain4p,
    strain1n,
    strain2n,
    strain3n,
    strain4n,

    stress1p,
    stress2p,
    stress3p,
    stress4p,
    stress1n,
    stress2n,
    stress3n,
    stress4n,


    rDispP,
    rForceP,
    uForceP,
    rDispN,
    rForceN,
    uForceN,


    gammaK1,
    gammaK2,
    gammaK3,
    gammaK4,
    gammaKLimit,

    gammaD1,
    gammaD2,
    gammaD3,
    gammaD4,
    gammaDLimit,

    gammaF1,
    gammaF2,
    gammaF3,
    gammaF4,
    gammaFLimit,

    gE) = inputs

    if dmgtype == "energy"
        dmgtype_key = 0
    elseif dmgtype == "cycle"
        dmgtype_key = 1
    end

    lines = @sprintf "*UEL property, elset = %s" elset

    line = @sprintf "%9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e" strain1p strain2p strain3p strain4p stress1p stress2p stress3p stress4p
    lines = [lines; line]

    line = @sprintf "%9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e" strain1n strain2n strain3n strain4n stress1n stress2n stress3n stress4n
    lines = [lines; line]

    line = @sprintf "%9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e" rDispP rForceP uForceP rDispN rForceN uForceN gammaK1 gammaK2
    lines = [lines; line]

    line = @sprintf "%9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e"  gammaK3 gammaK4 gammaKLimit gammaD1 gammaD2 gammaD3 gammaD4 gammaDLimit
    lines = [lines; line]

    line = @sprintf "%9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %9.6e, %d, %d"  gammaF1 gammaF2 gammaF3 gammaF4 gammaFLimit gE dmgtype_key dof[1] 
    lines = [lines; line]

     line = @sprintf "%d"  dof[2]
    lines = [lines; line]

    return lines

end


end # module DingConnectorUEL
