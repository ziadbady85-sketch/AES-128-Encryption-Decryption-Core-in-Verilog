module AES_Encryption_tb ;

reg clk , rst , start , valid ;
reg [7:0] in , key ;
wire [7:0] out , key_out ;
wire valid_out , done , start_dec ;

reg [127:0] plain_text , cipher_text , key_text , keyout_text;
integer cyc_count ;

AES_Encryption DUT(.clk(clk),.rst(rst),.start(start),.valid(valid),.in(in),.key(key),.out(out),.key_out(key_out),.valid_out(valid_out),.done(done),.start_dec(start_dec)) ;

initial begin
	clk = 0 ;
	forever #1 clk = ~clk ;
end

initial begin

	$readmemh("sbox.txt" , DUT.S_Box) ;
	$readmemh("log.txt"  , DUT.L_Table) ;
	$readmemh("exp.txt"  , DUT.E_Table) ;
	$readmemh("mix.txt"  , DUT.Mix_matrix_1) ;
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

	in = 8'h54 ;    key = 8'h54 ;	@(negedge clk) ;	start = 0 ;	in = 8'h77 ;	key = 8'h68 ;	@(negedge clk) ;	in = 8'h6f ;	key = 8'h61 ;	@(negedge clk) ;	in = 8'h20 ;	key = 8'h74 ;	@(negedge clk) ;

	in = 8'h4f ;	key = 8'h73 ;	@(negedge clk) ;	in = 8'h6e ;	key = 8'h20 ;	@(negedge clk) ;	in = 8'h65 ;	key = 8'h6d ;	@(negedge clk) ;	in = 8'h20 ;	key = 8'h79 ; @(negedge clk) ;

	in = 8'h4e ;	key = 8'h20 ;	@(negedge clk) ;	in = 8'h69 ;	key = 8'h4b ;	@(negedge clk) ;	in = 8'h6e ;	key = 8'h75 ;	@(negedge clk) ;	in = 8'h65 ;	key = 8'h6e ; @(negedge clk) ;

	in = 8'h20 ;	key = 8'h67 ;	@(negedge clk) ;	in = 8'h54 ;	key = 8'h20 ;	@(negedge clk) ;	in = 8'h77 ;	key = 8'h46 ;	@(negedge clk) ;	in = 8'h6f ;	key = 8'h75 ; @(negedge clk) ;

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
	$display ("key10 as a Hexa         = %h ",keyout_text) ;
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
		keyout_text <= 0 ;
		cipher_text <= 0 ;
		cyc_count <= 0 ;
		
	end
	else begin
		if (valid) begin
			plain_text <= {plain_text[119:0] , in} ;
			key_text        <= {key_text[119:0] , key} ;
			
		end
	
		if (valid_out) begin
			cipher_text <= {cipher_text[119:0] , out} ;
			keyout_text <= {keyout_text[119:0] , key_out} ;
		end

		if (!done) begin
			cyc_count <= cyc_count + 1 ;
		end

	end


end

endmodule
