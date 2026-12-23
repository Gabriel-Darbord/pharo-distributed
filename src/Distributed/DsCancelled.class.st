"
I say that a task has no value because someone cancelled it, or stopped its pool.

	future := pool submit: [ 1 hour wait ].
	future cancel.
	future value ""signals me""
"
Class {
	#name : 'DsCancelled',
	#superclass : 'DsError',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
