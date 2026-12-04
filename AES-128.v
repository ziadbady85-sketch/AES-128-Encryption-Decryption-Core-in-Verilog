module AES_128 #(parameter Width = 8 , count = 16 , Rounds = 10)(
	input clk , rst , start , valid ,
	input [Width-1:0] plain_text_in , key ,
	output [Width-1:0] plain_text_out , 
	output valid_out , Done ) ;

wire [Width-1:0] cipher_text , K10 ;
wire cipher_text_valid , Encryption_Done , start_dec ;


AES_Encryption enc (.clk(clk),.rst(rst),.start(start),.valid(valid),.in(plain_text_in),.key(key),.out(cipher_text),.key_out(K10),.valid_out(cipher_text_valid),.done(Encryption_Done),.start_dec(start_dec)) ;

AES_Decryption dec (.clk(clk),.rst(rst),.start(start_dec),.valid(cipher_text_valid),.in(cipher_text),.key(K10),.out(plain_text_out),.valid_out(valid_out),.done(Done)) ;

endmodule 