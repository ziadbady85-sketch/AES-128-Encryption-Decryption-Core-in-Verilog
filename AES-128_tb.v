module AES_128_tb #(parameter Width = 8 , count = 16 , Rounds = 10) ;

reg clk , rst , start , valid ;
reg [7:0] plain_text_in , key ;
wire [7:0] plain_text_out ;
wire valid_out , Done ;


AES_128 DUT (.clk(clk),.rst(rst),.start(start),.valid(valid),.plain_text_in(plain_text_in),.key(key),.plain_text_out(plain_text_out),.valid_out(valid_out),.Done(Done)) ;


reg [127:0] plain_text , plain_text_d , cipher_text , key_text , k10 ;
integer cyc_count ;

initial begin
	clk = 0 ;
	forever #1 clk = ~clk ;
end

initial begin

	$readmemh("sbox.txt" , DUT.enc.S_Box) ;
	$readmemh("log.txt"  , DUT.enc.L_Table) ;
	$readmemh("exp.txt"  , DUT.enc.E_Table) ;
	$readmemh("mix.txt"  , DUT.enc.Mix_matrix_1) ;
	$readmemh("Rcon.txt" , DUT.enc.Rcon) ;

	$readmemh("sbox.txt" , DUT.dec.S_Box) ;
	$readmemh("insbox.txt" , DUT.dec.INS_Box) ;
	$readmemh("log.txt"  , DUT.dec.L_Table) ;
	$readmemh("exp.txt"  , DUT.dec.E_Table) ;
	$readmemh("inmix.txt"  , DUT.dec.Mix_matrix_1) ;
	$readmemh("Rcon.txt" , DUT.dec.Rcon) ;
	

	rst = 1 ;
	start = 0 ;
	valid = 0 ;
	plain_text_in = 0 ;
	key = 0 ;
	@(negedge clk) ;
	rst = 0 ;
	start = 1 ;
	valid = 1 ;

	@(negedge clk) ;

	plain_text_in = 8'h4d ;    key = 8'h49 ;	@(negedge clk) ;	start = 0 ;	plain_text_in = 8'h79 ;	key = 8'h27 ;	@(negedge clk) ;	plain_text_in = 8'h20 ;	key = 8'h6d ;	@(negedge clk) ;	plain_text_in = 8'h4e ;	key = 8'h20 ; @(negedge clk) ;

	plain_text_in = 8'h61 ;	key = 8'h52 ;	@(negedge clk) ;	plain_text_in = 8'h6d ;	key = 8'h54 ;	@(negedge clk) ;	plain_text_in = 8'h65 ;	key = 8'h4c ;	@(negedge clk) ;	plain_text_in = 8'h20 ;	key = 8'h20 ; @(negedge clk) ;

	plain_text_in = 8'h49 ;	key = 8'h45 ;	@(negedge clk) ;	plain_text_in = 8'h73 ;	key = 8'h6e ;	@(negedge clk) ;	plain_text_in = 8'h20 ;	key = 8'h67 ;	@(negedge clk) ;	plain_text_in = 8'h5a ;	key = 8'h69 ; @(negedge clk) ;

	plain_text_in = 8'h69 ;	key = 8'h6e ;	@(negedge clk) ;	plain_text_in = 8'h61 ;	key = 8'h65 ;	@(negedge clk) ;	plain_text_in = 8'h64 ;	key = 8'h65 ;	@(negedge clk) ;	plain_text_in = 8'h2e ;	key = 8'h72 ; @(negedge clk) ;
	
	valid = 0 ;

	@(posedge Done) ;
	$display ("Number of cycles = %d",cyc_count) ;
	 repeat (2) begin
	 	@(negedge clk) ;
	 end
	$display (" ") ;
	$display ("Before Encryption") ;
	$display ("plain_text as a String  = %s ",plain_text) ;
	$display ("plain_text as a Hexa    = %h ",plain_text) ;
	$display ("key as a String         = %s ",key_text) ;
	$display ("key as a Hexa           = %h ",key_text) ;
	$display (" ") ;
	$display ("After Encryption") ;
	$display ("cipher_text as a String = %s ",cipher_text) ;
	$display ("cipher_text as a Hexa   = %h ",cipher_text) ;
	$display ("key10 as a String       = %s ",k10) ;
	$display ("key10 as a Hexa         = %h ",k10) ;
	$display (" ") ;
	$display ("After Decryption") ;
	$display ("plain_text as a String  = %s ",plain_text_d) ;
	$display ("plain_text as a Hexa    = %h ",plain_text_d) ;
	
	$stop ;

end

initial begin
		#2000 ;
		$display("TIMEOUT") ;
		$stop ;
end


always @(posedge clk or posedge rst) begin
	if (rst) begin
		plain_text   <= 0 ;
		plain_text_d <= 0 ;
		key_text     <= 0 ;
		k10          <= 0 ;
		cipher_text  <= 0 ;
		cyc_count    <= 0 ;
		
	end
	else begin
		if (valid) begin
			plain_text <= {plain_text[119:0] , plain_text_in} ;
			key_text   <= {key_text[119:0] , key}  ;
			
		end
	
		if (DUT.enc.valid_out) begin
			cipher_text <= {cipher_text[119:0] , DUT.enc.out} ;
			k10 <= {k10[119:0] , DUT.enc.key_out} ;
		end

		if (!Done) begin
			cyc_count <= cyc_count + 1 ;
		end

		if (valid_out) begin
			plain_text_d <= {plain_text_d[119:0] , plain_text_out} ;
		end

	end


end

endmodule