"
I say that a task ended each worker that ran it, or that no worker starts. The task is not tried again: it would end the next one too.

	(pool submit: [ Smalltalk exitFailure ]) value
"
Class {
	#name : 'DsWorkersLost',
	#superclass : 'DsError',
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}
