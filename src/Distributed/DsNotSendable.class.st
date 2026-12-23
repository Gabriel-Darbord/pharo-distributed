"
I say that a block or an object cannot go to another image, and why. I am signaled before anything leaves this one.

	pool submit: [ self size ]
	""DsNotSendable: The block [ self size ] uses self...""

`docs/tasks.md` lists what can be sent.
"
Class {
	#name : 'DsNotSendable',
	#superclass : 'DsError',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
