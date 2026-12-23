"
I am what this library signals when it cannot do what it was asked. Catch me to catch them all.

	[ pool submit: [ 1 / 0 ] ] value value
		on: DsError
		do: [ :error | error messageText ]
"
Class {
	#name : 'DsError',
	#superclass : 'Error',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
