"
I say that the two sides of a connection do not work together: one of them does not know the secret, does not speak the protocol, or has other code. `DsPool>>refusals` keeps the text of each refusal.

	pool refusals
"
Class {
	#name : 'DsRefused',
	#superclass : 'DsError',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
