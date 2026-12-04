module AES_Encryption #(parameter Width = 8 , count = 16 , Rounds = 10)(
	input clk , rst , start , valid ,
	input [Width-1:0] in , key ,
	output reg [Width-1:0] out , key_out ,
	output reg valid_out , done ,
	output start_dec) ;

reg [Width*$clog2(count)-1:0] state_matrix     [0:$clog2(count)-1] ;
reg [Width*$clog2(count)-1:0] Round_Key_matrix [0:$clog2(count)-1] ;
reg [Width*$clog2(count)-1:0] New_matrix_1     [0:$clog2(count)-1] ;
reg [Width*$clog2(count)-1:0] New_matrix_2     [0:$clog2(count)-1] ;
reg [Width*$clog2(count)-1:0] Mix_matrix_1     [0:$clog2(count)-1] ;
reg [Width*$clog2(count)-1:0] Mix_matrix_2     [0:$clog2(count)-1] ;

reg [Width*count-1:0] S_Box   [0:count-1] ;
reg [Width*count-1:0] L_Table [0:count-1] ;
reg [Width*count-1:0] E_Table [0:count-1] ;

reg [Width-1:0] W0 [0:$clog2(count)-1] ;
reg [Width-1:0] W1 [0:$clog2(count)-1] ;
reg [Width-1:0] W2 [0:$clog2(count)-1] ;
reg [Width-1:0] W3 [0:$clog2(count)-1] ;
reg [Width-1:0] Rot_Word_W3 [0:$clog2(count)-1] ;
reg [Width-1:0] Sub_Word_W3 [0:$clog2(count)-1] ;
reg [Width*Rounds-1:0] Rcon [0:$clog2(count)-1] ;
reg [Width-1:0] Sub_Xor_Rcon [0:$clog2(count)-1] ;

reg load , mix ;
reg [2:0] state ;
reg [1:0] SL1_counter , SL2_counter ;
reg [3:0] LL_counter ;
reg [3:0] Rounds_counter ;

localparam IDLE          = 3'b000 ;
localparam LOAD          = 3'b001 ;
localparam Add_Round_Key = 3'b010 ;
localparam Sub_Bytes     = 3'b011 ;
localparam Shift_Rows    = 3'b100 ;
localparam Mix_Columns   = 3'b101 ;
localparam Gen_Round_Key = 3'b110 ;
localparam Done          = 3'b111 ;

assign start_dec = (state == Done && LL_counter == 0)? 1 : 0 ;

function [Width-1:0] gmul ;
	input [Width-1:0] a , b ;
	reg [8:0] s ;
	begin
		if (a == 0 || b == 0) gmul = 0 ;
		else begin
			s = L_Table[a[Width-1-:Width/2]][(Width*count-1) - Width*a[Width/2-1-:Width/2] -: Width] + L_Table[b[Width-1-:Width/2]][(Width*count-1) - Width*b[Width/2-1-:Width/2] -: Width] ;
			if (s >= 255) s = s - 255 ;
			gmul = E_Table[s[7:4]][(Width*count-1) - Width*s[3:0] -: Width] ;
		end
	end
endfunction

integer i , n , m ;
always @(posedge clk or posedge rst) begin
	if (rst) begin
		for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
			state_matrix[i] <= 0 ;
			Mix_matrix_2[i] <= 0 ;
			New_matrix_1[i] <= 0 ;
			New_matrix_2[i] <= 0 ; 
			Round_Key_matrix[i] <= 0 ;
			W3[i] <= 0 ;
			W1[i] <= 0 ;
			W2[i] <= 0 ;
			W0[i] <= 0 ;
			Rot_Word_W3[i] <= 0 ;
			Sub_Word_W3[i] <= 0 ;
			Sub_Xor_Rcon[i] <= 0 ;
		end
		state <= IDLE ;
		out <= 0 ;
		key_out <= 0 ;
		load <= 0 ;
		SL1_counter <= 0 ;
		SL2_counter <= 3 ;
		LL_counter  <= 0 ;
		Rounds_counter <= 0 ;
		mix <= 0 ;
		valid_out <= 0 ;
		done <= 0 ;
		
	end
	else begin
		mix <= 0 ;
		load <= 0 ;
		valid_out <= 0 ;
		done <= 0 ;
		out <= 0 ;
		key_out <= 0 ;
		if (Rounds_counter==Rounds && state != Done) begin
			SL1_counter <= 0 ;
			SL2_counter <= 3 ;
			LL_counter  <= 0 ;
		end

		case (state)
			IDLE : begin
				for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
					state_matrix[i] <= 0 ;
					Mix_matrix_2[i] <= 0 ;
					New_matrix_1[i] <= 0 ;
					New_matrix_2[i] <= 0 ; 
					Round_Key_matrix[i] <= 0 ;
					W3[i] <= 0 ;
					W1[i] <= 0 ;
					W2[i] <= 0 ;
					W0[i] <= 0 ;
					Rot_Word_W3[i] <= 0 ;
					Sub_Word_W3[i] <= 0 ;
					Sub_Xor_Rcon[i] <= 0 ;
				end

				if (start) begin
					state <= LOAD ;
				end
				SL1_counter <= 0 ;
				SL2_counter <= 3 ;
				LL_counter  <= 0 ;
				Rounds_counter <= 0 ;

			end

			LOAD :begin
				if (valid) begin
					state_matrix[SL1_counter][SL2_counter*Width +: Width] <= in ;
					Round_Key_matrix[SL1_counter][SL2_counter*Width +: Width] <= key ;
					SL1_counter <= SL1_counter + 1 ;
					LL_counter  <= LL_counter + 1 ;
					if (SL1_counter==3) begin
						SL2_counter <= SL2_counter - 1 ;
					end
					
				end

				if (LL_counter==count-1) begin
					load <= 1 ;
						
				end

				if (load) begin
					state <= Add_Round_Key ;
					for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
						W3[i] <= Round_Key_matrix[i][7:0] ; 
					end
				end

				
			end

			Gen_Round_Key : begin
				
				LL_counter <= LL_counter + 1 ;
				for (i = 0 ; i < $clog2(count) ; i = i + 1 ) begin
					case (LL_counter)
						0 : begin
							if (i < $clog2(count)-1) begin
								Rot_Word_W3[i] <= W3[i+1] ;
							end
							else begin
								Rot_Word_W3[3] <= W3[0] ;
							end
						end

						1 : begin
							Sub_Word_W3[i] <= S_Box[Rot_Word_W3[i][Width-1-:Width/2]][(Width*count-1) - Width*Rot_Word_W3[i][Width/2-1-:Width/2]-:Width] ;							
						end

						2 : begin
							Sub_Xor_Rcon[i] <= Sub_Word_W3[i] ^ Rcon[i][(Width*Rounds-1)- (Rounds_counter-1)*Width -: Width] ;
						end

						3 : begin
							W0[i] <= Sub_Xor_Rcon[i] ^ Round_Key_matrix[i][(Width*$clog2(count)-1) -: Width] ;
						end

						4 : begin
							W1[i] <= Round_Key_matrix[i][23:16] ^ W0[i] ;
						end

						5 : begin
							W2[i] <= Round_Key_matrix[i][15:8] ^ W1[i] ;
						end

						6 : begin
							W3[i] <= Round_Key_matrix[i][7:0] ^ W2[i] ;
						end

						7 : begin
							state <= Add_Round_Key ;
							LL_counter <= 0 ;
							for (n = 0 ; n < $clog2(count) ; n = n + 1) begin
								Round_Key_matrix[n][31:24] <= W0[n] ;
								Round_Key_matrix[n][23:16] <= W1[n] ;
								Round_Key_matrix[n][15:8]  <= W2[n] ;
								Round_Key_matrix[n][7:0]   <= W3[n] ;
							end
						end

						default : LL_counter <= 0 ;
					endcase
			    end

			end

			Add_Round_Key : begin
				if (Rounds_counter == 0) begin
					for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
						New_matrix_1[i] <= state_matrix[i] ^ Round_Key_matrix[i] ; 
					end
					state <= Sub_Bytes ;
				end

				else if (Rounds_counter < Rounds) begin
					for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
						New_matrix_1[i] <= New_matrix_2[i] ^ Round_Key_matrix[i] ; 
					end
					state <= Sub_Bytes ;
				end

				else begin
					for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
						New_matrix_2[i] <= New_matrix_1[i] ^ Round_Key_matrix[i] ; 
					end
					state <= Done ;
				end

			end

			Sub_Bytes : begin
				for (i = $clog2(count)-1 ; i >= 0 ; i = i - 1) begin
					for (n = 0 ; n < $clog2(count) ; n = n + 1) begin
						New_matrix_2[n][i*Width+:Width] <= S_Box[New_matrix_1[n][i*Width+4 +: Width/2]][(Width*count-1) - Width*New_matrix_1[n][i*Width +: Width/2] -:Width] ; 
					end	
				end
				Rounds_counter <= Rounds_counter + 1 ;
				state <= Shift_Rows ;
			end

			Shift_Rows : begin
				
				New_matrix_1[0] <=  New_matrix_2[0] ;
				New_matrix_1[1] <= {New_matrix_2[1][23:16] , New_matrix_2[1][15:8] , New_matrix_2[1][7:0] , New_matrix_2[1][31:24]} ;
				New_matrix_1[2] <= {New_matrix_2[2][15:8] , New_matrix_2[2][7:0] , New_matrix_2[2][31:24] , New_matrix_2[2][23:16]} ;
				New_matrix_1[3] <= {New_matrix_2[3][7:0] , New_matrix_2[3][31:24] , New_matrix_2[3][23:16] , New_matrix_2[3][15:8]} ;
				
				if (Rounds_counter==Rounds) begin
					state <= Gen_Round_Key ;
				end
				else begin
					state <= Mix_Columns ;
				end

				for (i = 0 ; i < $clog2(count) ; i = i + 1) begin
						W3[i] <= Round_Key_matrix[i][7:0] ; 
				end
			end

			Mix_Columns : begin

				for (n = 0 ; n < $clog2(count) ; n = n + 1) begin
					for (m = 0 ; m < $clog2(count) ; m = m + 1) begin
						New_matrix_2[m][31-n*Width -: Width] <= gmul(New_matrix_1[0][31-n*Width -: Width] , Mix_matrix_1[m][31:24]) ^
																gmul(New_matrix_1[1][31-n*Width -: Width] , Mix_matrix_1[m][23:16]) ^
																gmul(New_matrix_1[2][31-n*Width -: Width] , Mix_matrix_1[m][15:8])  ^
																gmul(New_matrix_1[3][31-n*Width -: Width] , Mix_matrix_1[m][7:0]) ;
					end
				end

				state <= Gen_Round_Key ;

			end

		Done : begin
			valid_out <= 1 ;
			out <= New_matrix_2[SL1_counter][SL2_counter*Width +: Width] ;
			key_out <= Round_Key_matrix[SL1_counter][SL2_counter*Width +: Width] ;
					SL1_counter <= SL1_counter + 1 ;
					LL_counter  <= LL_counter + 1 ;
					if (SL1_counter==3) begin
						SL2_counter <= SL2_counter - 1 ;
					end
			
				if (LL_counter==count-1) begin
					state <= IDLE ;
					Rounds_counter <= 0 ;
					done <= 1 ;
				end
		end

		default : begin
			state <= IDLE ;
		end 
	endcase


	end
end

endmodule