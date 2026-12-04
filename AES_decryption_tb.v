module AES_Decryption_tb ;

reg clk , rst , start , valid ;
reg [7:0] in , key ;
wire [7:0] out  ;
wire valid_out , done ;

reg [127:0] plain_text , cipher_text , key_text ;
integer cyc_count ;

AES_Decryption DUT(.clk(clk),.rst(rst),.start(start),.valid(valid),.in(in),.key(key),.out(out),.valid_out(valid_out),.done(done)) ;

initial begin
	clk = 0 ;
	forever #1 clk = ~clk ;
end

initial begin

	$readmemh("sbox.txt" , DUT.S_Box) ;
	$readmemh("insbox.txt" , DUT.INS_Box) ;
	$readmemh("log.txt"  , DUT.L_Table) ;
	$readmemh("exp.txt"  , DUT.E_Table) ;
	$readmemh("inmix.txt"  , DUT.Mix_matrix_1) ;
	$readmemh("Rcon.txt"  , DUT.Rcon) ;
	

	rst = 1 ;
	start = 0 ;
	valid = 0 ;
	in = 0 ;
	key = 0 ;
	@(negedge clk) ;
	rst = 0 ;
	start = 1 ;
	valid = 1 ;

	@(negedge clk) ;
	
	in = 8'h29 ;    key = 8'h28 ;	@(negedge clk) ;	start = 0 ;	in = 8'hc3 ;	key = 8'hfd ;	@(negedge clk) ;	in = 8'h50 ;	key = 8'hde ;	@(negedge clk) ;	in = 8'h5f ;	key = 8'hf8 ;	@(negedge clk) ;

	in = 8'h57 ;	key = 8'h6d ;	@(negedge clk) ;	in = 8'h14 ;	key = 8'ha4 ;	@(negedge clk) ;	in = 8'h20 ;	key = 8'h24 ;	@(negedge clk) ;	in = 8'hf6 ;	key = 8'h4a ; @(negedge clk) ;

	in = 8'h40 ;	key = 8'hcc ;	@(negedge clk) ;	in = 8'h22 ;	key = 8'hc0 ;	@(negedge clk) ;	in = 8'h99 ;	key = 8'ha4 ;	@(negedge clk) ;	in = 8'hb3 ;	key = 8'hfe ; @(negedge clk) ;

	in = 8'h1a ;	key = 8'h3b ;	@(negedge clk) ;	in = 8'h02 ;	key = 8'h31 ;	@(negedge clk) ;	in = 8'hd7 ;	key = 8'h6f ;	@(negedge clk) ;	in = 8'h3a ;	key = 8'h26 ; @(negedge clk) ;

	valid = 0 ;

	@(posedge done) ;
	$display ("Number of cycles = %d",cyc_count) ;
	 repeat (2) begin
	 	@(negedge clk) ;
	 end
	$display ("plain_text as a String  = %s ",plain_text) ;
	$display ("cipher_text as a String = %s ",cipher_text) ;
	$display ("key as a String         = %s ",key_text) ;

	$display ("plain_text as a Hexa    = %h ",plain_text) ;
	$display ("cipher_text as a Hexa   = %h ",cipher_text) ;
	$display ("key as a Hexa           = %h ",key_text) ;

	$stop ;

end

initial begin
		#1000 ;
		$display("TIMEOUT") ;
		$stop ;
end

always @(posedge clk or posedge rst) begin
	if (rst) begin
		plain_text <= 0 ;
		key_text        <= 0 ;
		cipher_text <= 0 ;
		cyc_count <= 0 ;
		
	end
	else begin
		if (valid) begin
			cipher_text <= {cipher_text[119:0] , in} ;
			key_text        <= {key_text[119:0] , key} ;
			
		end
	
		if (valid_out) begin
			plain_text <= {plain_text[119:0] , out} ;
		end

		if (!done) begin
			cyc_count <= cyc_count + 1 ;
		end

	end


end

endmodule

